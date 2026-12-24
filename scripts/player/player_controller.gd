class_name PlayerController
extends CharacterBody3D

## Articulated third-person character with walk/run/jump, procedural limb animation,
## smooth orbit camera (mouse + touch drag + wall collision avoidance),
## and seamless vehicle enter/exit ([E] / [F] / touch button).

const WALK_SPEED := 5.2
const RUN_SPEED := 9.2
const JUMP_VEL := 7.6
const GRAVITY := 18.0
const INTERACT_DIST := 4.4

var cam_yaw: float = -0.35
var cam_pitch: float = -0.26
var cam_distance: float = 5.4
var shake_amount: float = 0.0
var nearest_car: CarController = null
var mouse_captured: bool = false

var _visual: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _anim_player: AnimationPlayer = null
var _cur_anim: String = ""
var _anim_phase: float = 0.0
var _camera: Camera3D

var _cam_pivot: Node3D
var test_override: bool = false
var test_move_vec: Vector2 = Vector2.ZERO


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(45.0)
	floor_snap_length = 0.35

	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.78
	cs.shape = cap
	cs.position = Vector3(0, 0.90, 0)
	add_child(cs)

	_build_character_mesh()

	_cam_pivot = Node3D.new()
	_cam_pivot.name = "CameraPivot"
	_cam_pivot.top_level = true
	add_child(_cam_pivot)

	_camera = Camera3D.new()
	_camera.current = true
	_camera.fov = 68.0
	_camera.near = 0.15
	_camera.far = 420.0
	_cam_pivot.add_child(_camera)

	GameManager.register_player(self)


func _build_character_mesh() -> void:
	_visual = Node3D.new()
	add_child(_visual)

	# Use real rigged & animated human GLB (Idle / Walk / Run!)
	if ResourceLoader.exists("res://assets/models/cc0/soldier.glb"):
		var s_sc := load("res://assets/models/cc0/soldier.glb") as PackedScene
		var inst := s_sc.instantiate() as Node3D
		inst.scale = Vector3(1.0, 1.0, 1.0)
		inst.position = Vector3(0, 0.0, 0)
		# Mute bright tan armor into sleek dark charcoal street/tactical look
		_tint_player_meshes(inst, Color(0.52, 0.56, 0.62))
		_visual.add_child(inst)
		_anim_player = _find_anim_player(inst)
		if _anim_player:
			for an in ["Idle", "Walk", "Run"]:
				if _anim_player.has_animation(an):
					var anim := _anim_player.get_animation(an)
					anim.loop_mode = Animation.LOOP_LINEAR
			_play_anim("Idle")
		_add_contact_shadow()
		return

	var mat_skin := _mat(Color(0.84, 0.66, 0.54), 0.72)
	var mat_jacket := _mat(Color(0.14, 0.44, 0.48), 0.62)  # Original Solmar teal jacket
	var mat_shirt := _mat(Color(0.92, 0.90, 0.86), 0.78)
	var mat_pants := _mat(Color(0.18, 0.21, 0.28), 0.82)
	var mat_shoes := _mat(Color(0.90, 0.88, 0.84), 0.58)
	var mat_hair := _mat(Color(0.14, 0.11, 0.09), 0.82)
	var mat_pack := _mat(Color(0.18, 0.15, 0.14), 0.76)

	# Rounded athletic torso + jacket collar + compact backpack
	_add_capsule_part(_visual, Vector3(0, 1.18, 0), 0.19, 0.56, mat_jacket, Vector3(1.18, 1.0, 0.76))
	_add_part(_visual, Vector3(0, 1.16, -0.11), Vector3(0.16, 0.42, 0.05), mat_shirt)
	_add_part(_visual, Vector3(0, 1.22, 0.16), Vector3(0.28, 0.34, 0.13), mat_pack)
	# Neck & rounded head & hair & sunglasses
	_add_capsule_part(_visual, Vector3(0, 1.49, 0), 0.065, 0.16, mat_skin)
	_add_sphere_part(_visual, Vector3(0, 1.66, 0), Vector3(0.135, 0.155, 0.145), mat_skin)
	_add_sphere_part(_visual, Vector3(0, 1.72, 0.025), Vector3(0.142, 0.11, 0.15), mat_hair)
	_add_part(_visual, Vector3(0, 1.66, -0.13), Vector3(0.20, 0.055, 0.045), _mat(Color(0.06, 0.06, 0.08), 0.14, 0.65))

	# Articulated rounded Arms (pivoting at shoulders)
	_arm_l = Node3D.new()
	_arm_l.position = Vector3(-0.275, 1.38, 0)
	_visual.add_child(_arm_l)
	_add_capsule_part(_arm_l, Vector3(0, -0.22, 0), 0.068, 0.46, mat_jacket)
	_add_sphere_part(_arm_l, Vector3(0, -0.49, 0), Vector3(0.058, 0.065, 0.058), mat_skin)

	_arm_r = Node3D.new()
	_arm_r.position = Vector3(0.275, 1.38, 0)
	_visual.add_child(_arm_r)
	_add_capsule_part(_arm_r, Vector3(0, -0.22, 0), 0.068, 0.46, mat_jacket)
	_add_sphere_part(_arm_r, Vector3(0, -0.49, 0), Vector3(0.058, 0.065, 0.058), mat_skin)

	# Articulated rounded Legs & sneakers (pivoting at hips)
	_leg_l = Node3D.new()
	_leg_l.position = Vector3(-0.11, 0.90, 0)
	_visual.add_child(_leg_l)
	_add_capsule_part(_leg_l, Vector3(0, -0.40, 0), 0.085, 0.80, mat_pants)
	_add_capsule_part(_leg_l, Vector3(0, -0.84, -0.05), 0.075, 0.28, mat_shoes, Vector3(1.0, 0.68, 1.0), Vector3(PI * 0.5, 0, 0))

	_leg_r = Node3D.new()
	_leg_r.position = Vector3(0.11, 0.90, 0)
	_visual.add_child(_leg_r)
	_add_capsule_part(_leg_r, Vector3(0, -0.40, 0), 0.085, 0.80, mat_pants)
	_add_capsule_part(_leg_r, Vector3(0, -0.84, -0.05), 0.075, 0.28, mat_shoes, Vector3(1.0, 0.68, 1.0), Vector3(PI * 0.5, 0, 0))

	# Soft contact shadow blob beneath feet
	var sh_m := QuadMesh.new()
	sh_m.size = Vector2(1.05, 1.05)
	sh_m.orientation = PlaneMesh.FACE_Y
	var sh := MeshInstance3D.new()
	sh.mesh = sh_m
	sh.position = Vector3(0, 0.03, 0)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0, 0, 0, 0.36)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var grad := GradientTexture2D.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0, 0, 0, 0.65), Color(0, 0, 0, 0)])
	grad.gradient = g
	grad.fill = GradientTexture2D.FILL_RADIAL
	grad.fill_from = Vector2(0.5, 0.5)
	grad.fill_to = Vector2(0.95, 0.5)
	sm.albedo_texture = grad
	sh.material_override = sm
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(sh)


func _add_part(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)


func _add_capsule_part(parent: Node3D, pos: Vector3, radius: float, height: float, mat: Material, scl: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO) -> void:
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = maxf(height, radius * 2.0 + 0.01)
	cm.radial_segments = 10
	cm.rings = 4
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)


func _add_sphere_part(parent: Node3D, pos: Vector3, radii: Vector3, mat: Material) -> void:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 12
	sm.rings = 6
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.position = pos
	mi.scale = radii
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)


func _mat(col: Color, rough: float, met: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = met
	return m


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			mouse_captured = not mouse_captured
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if mouse_captured else Input.MOUSE_MODE_VISIBLE
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and not mouse_captured and not GameManager.is_touch_mode:
			# Allow smooth left-drag orbit on desktop without forcing mouse capture
			pass
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mouse_captured or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			cam_yaw -= mm.relative.x * 0.0055
			cam_pitch = clampf(cam_pitch - mm.relative.y * 0.0045, -1.05, 0.28)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and mouse_captured:
			mouse_captured = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif event.keycode == KEY_E or event.keycode == KEY_F:
			toggle_vehicle()
		elif event.keycode == KEY_T and GameManager.day_night:
			# Cycle lighting preset quickly: Noon -> Sunset -> Night -> Dusk
			var h: float = GameManager.day_night.time_of_day
			if h > 10.0 and h < 15.5:
				GameManager.day_night.set_time(17.7)
			elif h >= 15.5 and h < 20.0:
				GameManager.day_night.set_time(22.5)
			else:
				GameManager.day_night.set_time(12.8)


func toggle_vehicle() -> void:
	if GameManager.active_car and is_instance_valid(GameManager.active_car):
		var c: CarController = GameManager.active_car
		global_position = c.get_exit_position()
		rotation.y = c.rotation.y
		c.exit_driver()
		visible = true
		set_collision_layer_value(2, true)
		velocity = Vector3.ZERO
	elif nearest_car and is_instance_valid(nearest_car):
		nearest_car.enter_driver()
		visible = false
		set_collision_layer_value(2, false)
		cam_yaw = nearest_car.rotation.y


func trigger_camera_shake(amount: float) -> void:
	shake_amount = maxf(shake_amount, amount)


func _physics_process(delta: float) -> void:
	# Consume touch drag look delta
	var tlook := GameManager.consume_look_delta()
	if tlook.length_squared() > 0.001:
		cam_yaw -= tlook.x * 0.0055
		cam_pitch = clampf(cam_pitch - tlook.y * 0.0045, -1.05, 0.28)

	if GameManager.consume_interact():
		toggle_vehicle()

	if GameManager.active_car and is_instance_valid(GameManager.active_car):
		global_position = GameManager.active_car.global_position
		_update_camera_car(GameManager.active_car, delta)
		return

	_update_nearest_car()

	# Gather camera-relative movement vector
	var move_in := Vector2.ZERO
	if test_override:
		move_in = test_move_vec
	else:
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			move_in.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			move_in.y += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			move_in.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			move_in.x += 1.0
		if GameManager.touch_move.length_squared() > 0.01:
			move_in = GameManager.touch_move

	move_in = move_in.limit_length(1.0)
	var sprinting := Input.is_key_pressed(KEY_SHIFT) or GameManager.touch_sprint
	var target_spd := RUN_SPEED if sprinting else WALK_SPEED

	var cam_fwd := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var cam_right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var wish_dir := (cam_right * move_in.x + cam_fwd * (-move_in.y))
	if wish_dir.length_squared() > 0.001:
		wish_dir = wish_dir.normalized()
		var target_yaw := atan2(-wish_dir.x, -wish_dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(12.0 * delta, 0.0, 1.0))

	velocity.x = move_toward(velocity.x, wish_dir.x * target_spd, 34.0 * delta)
	velocity.z = move_toward(velocity.z, wish_dir.z * target_spd, 34.0 * delta)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_key_pressed(KEY_SPACE) or GameManager.consume_jump():
		velocity.y = JUMP_VEL

	move_and_slide()
	global_position.x = clampf(global_position.x, -193.0, 193.0)
	global_position.z = clampf(global_position.z, -193.0, 193.0)

	_animate_character(delta, Vector2(velocity.x, velocity.z).length(), not is_on_floor())
	_update_camera_foot(delta)


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for ch in node.get_children():
		var r := _find_anim_player(ch)
		if r:
			return r
	return null


func _tint_player_meshes(node: Node, tint: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for i in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(i)
				if m is StandardMaterial3D:
					var dm := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					dm.albedo_color = tint
					dm.roughness = 0.62
					mi.set_surface_override_material(i, dm)
	for ch in node.get_children():
		_tint_player_meshes(ch, tint)


func _play_anim(anim_name: String) -> void:
	if not _anim_player or _cur_anim == anim_name:
		return
	if _anim_player.has_animation(anim_name):
		_cur_anim = anim_name
		_anim_player.play(anim_name, 0.2)


func _add_contact_shadow() -> void:
	var sh_m := QuadMesh.new()
	sh_m.size = Vector2(1.15, 1.15)
	sh_m.orientation = PlaneMesh.FACE_Y
	var sh := MeshInstance3D.new()
	sh.mesh = sh_m
	sh.position = Vector3(0, 0.03, 0)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0, 0, 0, 0.42)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var grad := GradientTexture2D.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0, 0, 0, 0.65), Color(0, 0, 0, 0)])
	grad.gradient = g
	grad.fill = GradientTexture2D.FILL_RADIAL
	grad.fill_from = Vector2(0.5, 0.5)
	grad.fill_to = Vector2(0.95, 0.5)
	sm.albedo_texture = grad
	sh.material_override = sm
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(sh)


func _animate_character(delta: float, h_speed: float, airborne: bool) -> void:
	if _anim_player:
		if h_speed > 6.4:
			_play_anim("Run")
		elif h_speed > 0.35:
			_play_anim("Walk")
		else:
			_play_anim("Idle")
		return
	if airborne:
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.45, 10.0 * delta)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, -0.35, 10.0 * delta)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -0.6, 10.0 * delta)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -0.6, 10.0 * delta)
		return
	if h_speed > 0.35:
		var freq := 8.5 if h_speed < 6.5 else 13.0
		_anim_phase += delta * freq
		var swing := clampf(h_speed / 8.0, 0.2, 1.0) * 0.72
		_leg_l.rotation.x = sin(_anim_phase) * swing
		_leg_r.rotation.x = -sin(_anim_phase) * swing
		_arm_l.rotation.x = -sin(_anim_phase) * swing * 0.85
		_arm_r.rotation.x = sin(_anim_phase) * swing * 0.85
		_visual.position.y = absf(sin(_anim_phase)) * 0.055
	else:
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, 10.0 * delta)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, 10.0 * delta)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 0.0, 10.0 * delta)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 0.0, 10.0 * delta)
		_visual.position.y = lerpf(_visual.position.y, 0.0, 10.0 * delta)


func _update_nearest_car() -> void:
	var best: CarController = null
	var best_d := INTERACT_DIST
	for c in GameManager.cars:
		if not is_instance_valid(c):
			continue
		var d := global_position.distance_to(c.global_position)
		if d < best_d:
			best_d = d
			best = c as CarController
	nearest_car = best


func _update_camera_foot(delta: float) -> void:
	var pivot_target := global_position + Vector3(0, 1.55, 0)
	_apply_orbit_camera(pivot_target, 5.2, delta)


func _update_camera_car(car: CarController, delta: float) -> void:
	# Smooth chase camera gently auto-aligns behind car when moving!
	if car.speed_kmh > 8.0 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var target_yaw := car.rotation.y
		cam_yaw = lerp_angle(cam_yaw, target_yaw, clampf(3.0 * delta, 0.0, 1.0))
	var pivot_target := car.global_position + Vector3(0, 1.85, 0)
	var dyn_dist := 7.0 + clampf(car.speed_kmh * 0.028, 0.0, 2.2)
	_apply_orbit_camera(pivot_target, dyn_dist, delta)


func _apply_orbit_camera(target_pos: Vector3, desired_dist: float, delta: float) -> void:
	_cam_pivot.global_position = _cam_pivot.global_position.lerp(target_pos, clampf(16.0 * delta, 0.0, 1.0))
	var back_dir := Vector3(sin(cam_yaw) * cos(cam_pitch), -sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch)).normalized()
	var ideal_cam_pos := _cam_pivot.global_position + back_dir * desired_dist

	# Simple anti-wall-clipping raycast
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(_cam_pivot.global_position, ideal_cam_pos)
	q.exclude = [get_rid()]
	if GameManager.active_car and is_instance_valid(GameManager.active_car):
		q.exclude.append(GameManager.active_car.get_rid())
	var hit := space.intersect_ray(q)
	var final_dist := desired_dist
	if not hit.is_empty():
		final_dist = maxf(1.6, _cam_pivot.global_position.distance_to(hit["position"]) - 0.35)

	shake_amount = move_toward(shake_amount, 0.0, 2.0 * delta)
	var shake_off := Vector3(
		randf_range(-1, 1) * shake_amount,
		randf_range(-1, 1) * shake_amount,
		0.0
	) * 0.28

	_camera.global_position = _cam_pivot.global_position + back_dir * final_dist + shake_off
	_camera.look_at(_cam_pivot.global_position + Vector3(0, 0.15, 0), Vector3.UP)


func set_camera_override_transform(pos: Vector3, look_target: Vector3) -> void:
	_camera.global_position = pos
	_camera.look_at(look_target, Vector3.UP)


func get_camera() -> Camera3D:
	return _camera
