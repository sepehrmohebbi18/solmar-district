class_name CarController
extends RigidBody3D

## Punchy GTA-style 4-wheel raycast vehicle controller with drift, suspension pitch/roll,
## headlights, brake lights, tire smoke, collision impact shake/damage, and AI cruise mode.
## Builds visuals via CarMeshBuilder.build_car(car_type, paint_color).

@export var car_type: String = "sedan"
@export var paint_color: Color = Color(0.82, 0.18, 0.16)
@export var is_ai: bool = false

var is_player_driving: bool = false
var health: float = 100.0
var speed_kmh: float = 0.0
var current_steer: float = 0.0
var is_braking: bool = false
var is_drifting: bool = false

var visual_root: Node3D
var wheels: Array[Node3D] = []
var wheel_offsets: Array[Vector3] = []
var wheel_radius: float = 0.35
var headlight_mat: StandardMaterial3D
var taillight_mat: StandardMaterial3D
var police_red_mat: StandardMaterial3D
var police_blue_mat: StandardMaterial3D
var body_size: Vector3 = Vector3(1.9, 1.45, 4.4)

var _body_pivot: Node3D
var _wheel_spin: float = 0.0
var _spot_l: SpotLight3D
var _spot_r: SpotLight3D
var _beam_cone_l: MeshInstance3D
var _beam_cone_r: MeshInstance3D
var _smoke_l: CPUParticles3D
var _smoke_r: CPUParticles3D
var _flash_timer: float = 0.0
var _pitch_vis: float = 0.0
var _roll_vis: float = 0.0
var _prev_speed_fwd: float = 0.0
var _base_visual_y: float = -0.35
var _grounded_wheels: int = 4

# Collision & driving tuning
const MAX_SPEED := 31.0        # ~112 km/h feels thrilling in a 400m city!
const REVERSE_SPEED := 11.0
const ENGINE_ACCEL := 20.5
const BRAKE_FORCE := 34.0
const STEER_MAX := 0.56
const GRIP_NORMAL := 10.5
const GRIP_DRIFT := 2.6

# Automated test overrides (used by VerifyRunner)
var test_override: bool = false
var test_throttle: float = 0.0
var test_steer: float = 0.0
var test_handbrake: bool = false


func _ready() -> void:
	mass = 1350.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.18, 0)
	linear_damp = 0.38
	angular_damp = 3.2
	contact_monitor = true
	max_contacts_reported = 4
	can_sleep = false
	var pm := PhysicsMaterial.new()
	pm.friction = 0.0
	pm.rough = false
	pm.bounce = 0.06
	physics_material_override = pm
	body_entered.connect(_on_body_entered)

	# Build realistic vehicle meshes using standalone CarMeshBuilder
	var built: Dictionary = CarMeshBuilder.build_car(car_type, paint_color)
	visual_root = built["root"]
	wheels = built["wheels"]
	wheel_offsets = built["wheel_offsets"]
	wheel_radius = built["wheel_radius"]
	headlight_mat = built["headlight_mat"]
	taillight_mat = built["taillight_mat"]
	police_red_mat = built.get("police_red_mat")
	police_blue_mat = built.get("police_blue_mat")
	body_size = built.get("body_size", Vector3(1.9, 1.45, 4.4))

	# Body pivot allows smooth suspension pitch/roll while wheels track road
	_body_pivot = Node3D.new()
	_base_visual_y = -wheel_radius - 0.07
	_body_pivot.position = Vector3(0, _base_visual_y, 0)
	add_child(_body_pivot)
	_body_pivot.add_child(visual_root)

	# Dynamic collision box bottom flush with tire bottoms (so wheels sit right on asphalt y=0!)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(body_size.x * 0.96, body_size.y * 0.88, body_size.z * 0.94)
	cs.shape = sh
	cs.position = Vector3(0, _base_visual_y + sh.size.y * 0.5, 0)
	add_child(cs)

	# Soft ground contact shadow blob beneath every car (fake AO!)
	var sh_quad := QuadMesh.new()
	sh_quad.size = Vector2(body_size.x * 1.42, body_size.z * 1.24)
	sh_quad.orientation = PlaneMesh.FACE_Y
	var sh_mi := MeshInstance3D.new()
	sh_mi.mesh = sh_quad
	sh_mi.material_override = _make_blob_shadow_mat()
	sh_mi.position = Vector3(0, _base_visual_y + 0.03, 0)
	sh_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sh_mi)

	_setup_lights_and_particles()

	if is_ai:
		freeze = true
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC

	GameManager.register_car(self)


func _setup_lights_and_particles() -> void:
	var hl_z := -body_size.z * 0.5 - 0.05
	var hl_y := _base_visual_y + 0.68
	var hl_x := body_size.x * 0.34

	# Active SpotLight3Ds enabled ONLY on the player's car at dusk/night for crisp performance
	_spot_l = SpotLight3D.new()
	_spot_l.position = Vector3(-hl_x, hl_y, hl_z)
	_spot_l.light_color = Color(1.0, 0.94, 0.80)
	_spot_l.light_energy = 5.0
	_spot_l.spot_range = 32.0
	_spot_l.spot_angle = 36.0
	_spot_l.shadow_enabled = false
	_spot_l.visible = false
	add_child(_spot_l)

	_spot_r = _spot_l.duplicate() as SpotLight3D
	_spot_r.position = Vector3(hl_x, hl_y, hl_z)
	add_child(_spot_r)

	# Lightweight additive ground headlight cones (visible on ALL cars at night!)
	var cone_mat := StandardMaterial3D.new()
	cone_mat.albedo_color = Color(1.0, 0.92, 0.72, 0.14)
	cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cone_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cone_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var cone_m := QuadMesh.new()
	cone_m.size = Vector2(2.6, 8.5)
	cone_m.orientation = PlaneMesh.FACE_Y
	_beam_cone_l = MeshInstance3D.new()
	_beam_cone_l.mesh = cone_m
	_beam_cone_l.material_override = cone_mat
	_beam_cone_l.position = Vector3(-hl_x * 0.95, _base_visual_y + 0.06, hl_z - 4.3)
	_beam_cone_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_cone_l.visible = false
	add_child(_beam_cone_l)

	_beam_cone_r = _beam_cone_l.duplicate() as MeshInstance3D
	_beam_cone_r.position = Vector3(hl_x * 0.95, _base_visual_y + 0.06, hl_z - 4.3)
	add_child(_beam_cone_r)

	# Rear tire drift smoke particles
	_smoke_l = _make_tire_smoke()
	_smoke_r = _make_tire_smoke()
	_smoke_l.position = Vector3(-body_size.x * 0.42, _base_visual_y + 0.12, body_size.z * 0.30)
	_smoke_r.position = Vector3(body_size.x * 0.42, _base_visual_y + 0.12, body_size.z * 0.30)
	add_child(_smoke_l)
	add_child(_smoke_r)


func _make_tire_smoke() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 18
	p.lifetime = 0.55
	p.local_coords = false
	p.direction = Vector3(0, 1, 0.5)
	p.spread = 35.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.8
	p.gravity = Vector3(0, 0.8, 0)
	p.scale_amount_min = 0.35
	p.scale_amount_max = 1.15
	var m := SphereMesh.new()
	m.radius = 0.28
	m.height = 0.56
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.84, 0.84, 0.84, 0.42)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	p.mesh = m
	return p


func _make_blob_shadow_mat() -> StandardMaterial3D:
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in sz:
		for x in sz:
			var nx := (float(x) / float(sz - 1)) * 2.0 - 1.0
			var ny := (float(y) / float(sz - 1)) * 2.0 - 1.0
			var d := maxf(absf(nx), absf(ny))
			var edge := 1.0 - smoothstep(0.45, 1.0, length_approx(nx, ny))
			var a := clampf(edge * 0.62, 0.0, 0.62)
			img.set_pixel(x, y, Color(0, 0, 0, a if d < 1.0 else 0.0))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = 1
	return mat


func length_approx(x: float, y: float) -> float:
	return sqrt(x * x + y * y)


func enter_driver() -> void:
	is_player_driving = true
	if is_ai:
		is_ai = false
		freeze = false
	sleeping = false
	GameManager.set_active_car(self)


func exit_driver() -> void:
	is_player_driving = false
	is_braking = true
	test_override = false
	GameManager.set_active_car(null)


func get_exit_position() -> Vector3:
	var left_dir := -global_transform.basis.x
	var side_p := global_position + left_dir * (body_size.x * 0.9 + 0.95)
	return Vector3(side_p.x, maxf(side_p.y, 0.25), side_p.z)


func _physics_process(delta: float) -> void:
	_update_lights_visuals(delta)
	if is_ai and not is_player_driving:
		return

	# Vertical ground probe keeps car comfortably grounded over 16cm curbs & gas station pads
	var space := get_world_3d().direct_space_state
	var ray_origin := global_position + Vector3(0, 0.35, 0)
	var ray_end := global_position + Vector3(0, _base_visual_y - 0.35, 0)
	var q := PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	_grounded_wheels = 4 if not hit.is_empty() else 0

	var fwd := -global_transform.basis.z
	var right := global_transform.basis.x
	var v_fwd := linear_velocity.dot(fwd)
	var v_lat := linear_velocity.dot(right)
	speed_kmh = absf(v_fwd) * 3.6

	if is_player_driving:
		var throttle := 0.0
		var steer_in := 0.0
		var handbrake := false
		if test_override:
			throttle = test_throttle
			steer_in = test_steer
			handbrake = test_handbrake
		else:
			if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or GameManager.touch_gas:
				throttle += 1.0
			if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or GameManager.touch_brake:
				throttle -= 1.0
			if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
				steer_in += 1.0
			if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
				steer_in -= 1.0
			if absf(GameManager.touch_steer) > 0.05:
				steer_in = -GameManager.touch_steer
			handbrake = Input.is_key_pressed(KEY_SPACE) or GameManager.touch_handbrake

		current_steer = move_toward(current_steer, steer_in * STEER_MAX, 3.8 * delta)
		is_braking = (throttle < -0.1 and v_fwd > 1.2) or (throttle > 0.1 and v_fwd < -1.2) or handbrake
		is_drifting = handbrake and absf(v_fwd) > 6.5 and absf(v_lat) > 2.2

		if _grounded_wheels > 0:
			# Forward acceleration / braking
			var accel_f := 0.0
			if throttle > 0.05:
				if v_fwd < -0.6:
					accel_f = BRAKE_FORCE
				elif v_fwd < MAX_SPEED:
					accel_f = ENGINE_ACCEL * (1.0 - pow(maxf(0.0, v_fwd) / MAX_SPEED, 2.0) * 0.65)
			elif throttle < -0.05:
				if v_fwd > 0.6:
					accel_f = -BRAKE_FORCE
				elif v_fwd > -REVERSE_SPEED:
					accel_f = -ENGINE_ACCEL * 0.62
			if handbrake:
				linear_velocity = linear_velocity.move_toward(Vector3(0, linear_velocity.y, 0), 9.0 * delta)
			apply_central_force(fwd * (accel_f * mass))

			# Lateral tire grip (sharply drops on handbrake for juicy GTA drifting!)
			var grip := GRIP_DRIFT if handbrake else GRIP_NORMAL
			var lat_impulse := -right * clampf(v_lat * grip * delta, -absf(v_lat), absf(v_lat))
			linear_velocity += Vector3(lat_impulse.x, 0, lat_impulse.z)

			# Steering angular velocity proportional to forward speed
			var steer_speed_f := clampf(absf(v_fwd) / 6.5, 0.0, 1.0)
			var dir_sign := 1.0 if v_fwd >= -0.2 else -1.0
			var drift_boost := 1.48 if handbrake else 1.0
			var target_yaw_rate := current_steer * dir_sign * steer_speed_f * 2.55 * drift_boost
			# Reduce excessive yaw at top speed for crisp highway stability
			target_yaw_rate *= lerpf(1.0, 0.65, clampf(absf(v_fwd) / MAX_SPEED, 0.0, 1.0))
			angular_velocity.y = lerpf(angular_velocity.y, target_yaw_rate, 9.0 * delta)

			# Keep car upright against accidental curbs/bumps (self-righting torque!)
			rotation.x = lerpf(rotation.x, 0.0, 8.0 * delta)
			rotation.z = lerpf(rotation.z, 0.0, 8.0 * delta)
	else:
		# Parked car damping
		current_steer = move_toward(current_steer, 0.0, 4.0 * delta)
		is_braking = true
		is_drifting = false
		if _grounded_wheels > 0:
			var lat_d := -right * clampf(v_lat * 10.0 * delta, -absf(v_lat), absf(v_lat))
			linear_velocity += Vector3(lat_d.x, 0, lat_d.z)

	# Keep inside world walls
	global_position.x = clampf(global_position.x, -193.0, 193.0)
	global_position.z = clampf(global_position.z, -193.0, 193.0)

	# Visual suspension pitch/roll + spinning wheels + steering pivots + smoke
	var accel_vis := (v_fwd - _prev_speed_fwd) / maxf(delta, 0.001)
	_prev_speed_fwd = v_fwd
	_pitch_vis = lerpf(_pitch_vis, clampf(-accel_vis * 0.0038, -0.055, 0.055), 8.0 * delta)
	_roll_vis = lerpf(_roll_vis, clampf(-v_lat * 0.012 - current_steer * clampf(absf(v_fwd) * 0.008, 0, 0.06), -0.08, 0.08), 8.0 * delta)
	_body_pivot.rotation = Vector3(_pitch_vis, 0.0, _roll_vis)
	_spin_wheels(v_fwd, delta)
	if _smoke_l and _smoke_r:
		var emit_smoke := is_drifting or (is_player_driving and absf(v_lat) > 4.2)
		_smoke_l.emitting = emit_smoke
		_smoke_r.emitting = emit_smoke


func ai_drive_step(target_pos: Vector3, target_yaw: float, speed_mps: float, braking: bool, delta: float) -> void:
	is_braking = braking
	speed_kmh = speed_mps * 3.6
	var grounded_pos := Vector3(target_pos.x, -_base_visual_y, target_pos.z)
	global_position = global_position.lerp(grounded_pos, clampf(10.0 * delta, 0.0, 1.0))
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(6.5 * delta, 0.0, 1.0))
	_spin_wheels(speed_mps, delta)
	_update_lights_visuals(delta)


func _spin_wheels(v_fwd: float, delta: float) -> void:
	_wheel_spin -= (v_fwd / maxf(wheel_radius, 0.2)) * delta
	for i in wheels.size():
		var w := wheels[i]
		if not is_instance_valid(w):
			continue
		var steer_y := current_steer if i < 2 else 0.0
		w.rotation = Vector3(_wheel_spin, steer_y, 0.0)


func _update_lights_visuals(delta: float) -> void:
	var lights_on := false
	if GameManager.day_night:
		lights_on = GameManager.day_night.vehicle_lights_on
	if headlight_mat:
		headlight_mat.emission_energy_multiplier = 4.2 if lights_on else 0.25
	if taillight_mat:
		var tail_e := 4.8 if is_braking else (2.2 if lights_on else 0.18)
		taillight_mat.emission_energy_multiplier = tail_e

	if _spot_l and _spot_r:
		var show_spot := is_player_driving and lights_on
		_spot_l.visible = show_spot
		_spot_r.visible = show_spot
	if _beam_cone_l and _beam_cone_r:
		var show_cone := lights_on and (is_player_driving or is_ai)
		_beam_cone_l.visible = show_cone
		_beam_cone_r.visible = show_cone

	# Police flashing lightbar (ready for Phase 2!)
	if police_red_mat and police_blue_mat:
		_flash_timer += delta * 7.5
		var flip := sin(_flash_timer) > 0.0
		police_red_mat.emission_energy_multiplier = 6.0 if (flip and lights_on) or flip else 0.25
		police_blue_mat.emission_energy_multiplier = 6.0 if (not flip) else 0.25


func _on_body_entered(body: Node) -> void:
	if not is_player_driving:
		return
	var spd := linear_velocity.length()
	if spd > 4.5:
		var sev := clampf((spd - 4.0) / 22.0, 0.1, 1.0)
		health = maxf(0.0, health - sev * 8.0)
		GameManager.register_collision(sev)
		if body is CarController:
			GameManager.add_wanted_heat(sev + 0.35)
		if GameManager.audio:
			GameManager.audio.play_impact(sev)
		if GameManager.player and GameManager.player.has_method("trigger_camera_shake"):
			GameManager.player.trigger_camera_shake(sev * 0.45)
