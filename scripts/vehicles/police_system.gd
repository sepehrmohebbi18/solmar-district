class_name PoliceSystem
extends Node3D

## Spawns and directs active Police Cruiser pursuit AI when GameManager.wanted_stars >= 1.
## Uses HQ CarMeshBuilder "police" cruisers with flashing red/blue lightbars and pulsing siren halos.
## Despawns cleanly when the player loses their wanted stars and awards an escape bonus!

const MAX_UNITS := 3

var _car_scene: PackedScene
var _spawn_parent: Node3D
var _units: Array[Dictionary] = []
var _was_wanted: bool = false
var _spawn_cooldown: float = 0.0


func setup(p_car_scene: PackedScene, spawn_parent: Node3D) -> void:
	_car_scene = p_car_scene
	_spawn_parent = spawn_parent
	GameManager.police_system = self


func _process(delta: float) -> void:
	GameManager.police_positions.clear()
	var stars := GameManager.wanted_stars
	var target_count := mini(MAX_UNITS, stars)

	if stars > 0:
		_was_wanted = true
		_spawn_cooldown -= delta
		if _units.size() < target_count and _spawn_cooldown <= 0.0:
			_spawn_police_unit()
			_spawn_cooldown = 4.5
	elif _was_wanted:
		_was_wanted = false
		_clear_units()
		GameManager.add_money(150)
		GameManager.notification_posted.emit("Escaped Police! +$150")
		if GameManager.audio:
			GameManager.audio.play_pickup()

	_update_pursuit(delta)


func _spawn_police_unit() -> void:
	var focus := GameManager.get_player_focus_pos()
	# Pick nearest road intersection at least 48m away so cruiser doesn't pop right on player
	var best_pos := Vector3(135.0, 0.42, 45.0)
	var best_d := 9999.0
	for rx: float in CityLayout.ROAD_CENTERS:
		for rz: float in CityLayout.ROAD_CENTERS:
			var p := Vector3(rx, 0.42, rz)
			var d := p.distance_to(focus)
			if d > 48.0 and d < best_d:
				best_d = d
				best_pos = p

	var car := _car_scene.instantiate() as CarController
	car.car_type = "police"
	car.paint_color = Color(0.10, 0.12, 0.16)
	car.is_ai = true
	car.name = "PoliceCruiser_%d" % _units.size()
	_spawn_parent.add_child(car)
	car.global_position = best_pos
	car.look_at(Vector3(focus.x, best_pos.y, focus.z), Vector3.UP)

	# Add subtle pulsing siren OmniLight3D on roof so street lights up red/blue at night!
	var siren_light := OmniLight3D.new()
	siren_light.position = Vector3(0, 1.85, 0)
	siren_light.light_color = Color(1.0, 0.20, 0.20)
	siren_light.light_energy = 3.2
	siren_light.omni_range = 16.0
	siren_light.shadow_enabled = false
	car.add_child(siren_light)

	_units.append({
		"car": car,
		"light": siren_light,
		"flash": randf() * TAU,
		"stuck_t": 0.0,
		"last_pos": best_pos,
		"reverse_t": 0.0,
		"hit_cd": 0.0,
	})


func _update_pursuit(delta: float) -> void:
	var target := GameManager.get_player_focus_pos()
	var alive_units: Array[Dictionary] = []

	for u in _units:
		var car: CarController = u["car"]
		if not is_instance_valid(car) or car.is_player_driving:
			continue

		var sl: OmniLight3D = u["light"]
		u["flash"] = float(u["flash"]) + delta * 11.0
		if is_instance_valid(sl):
			sl.light_color = Color(1.0, 0.15, 0.15) if sin(float(u["flash"])) > 0.0 else Color(0.15, 0.45, 1.0)

		var pos := car.global_position
		var to_player := Vector3(target.x - pos.x, 0.0, target.z - pos.z)
		var dist := to_player.length()
		u["hit_cd"] = maxf(0.0, float(u["hit_cd"]) - delta)

		# Simple collision ram penalty when police catch up closely!
		if dist < 4.2 and float(u["hit_cd"]) <= 0.0:
			u["hit_cd"] = 2.4
			GameManager.damage_player(6.0)
			if GameManager.player and GameManager.player.has_method("trigger_camera_shake"):
				GameManager.player.trigger_camera_shake(0.35)
			if GameManager.audio:
				GameManager.audio.play_impact(0.55)

		# Smart street-grid steering toward player (raycast obstacle check + unstuck reverse!)
		var desire_dir := to_player.normalized() if dist > 0.5 else -car.global_transform.basis.z
		var speed_mps := clampf(9.0 + float(GameManager.wanted_stars) * 2.2, 10.0, 17.5)
		if dist < 5.5:
			speed_mps = 3.5

		# Forward obstacle raycast so police navigate around buildings smoothly
		var space := get_world_3d().direct_space_state
		var fwd := -car.global_transform.basis.z
		var ray_from := pos + Vector3(0, 0.8, 0)
		var ray_to := ray_from + desire_dir * 6.5
		var q := PhysicsRayQueryParameters3D.create(ray_from, ray_to)
		q.exclude = [car.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and hit["collider"] is StaticBody3D:
			# Steer sideways along street wall
			var nrm: Vector3 = hit["normal"]
			var slide := Vector3(-nrm.z, 0, nrm.x).normalized()
			if slide.dot(desire_dir) < 0.0:
				slide = -slide
			desire_dir = (slide * 0.85 + desire_dir * 0.15).normalized()

		if float(u["reverse_t"]) > 0.0:
			u["reverse_t"] = float(u["reverse_t"]) - delta
			var rev_target := pos - fwd * 5.0 * delta
			car.ai_drive_step(rev_target, car.rotation.y + 1.4 * delta, -4.0, true, delta)
		else:
			var next_pos := pos + desire_dir * speed_mps * delta
			var want_yaw := atan2(-desire_dir.x, -desire_dir.z)
			car.ai_drive_step(next_pos, want_yaw, speed_mps, dist < 7.0, delta)

			# Unstuck check
			if pos.distance_to(u["last_pos"]) < 0.25 * delta * 6.0 and dist > 7.0:
				u["stuck_t"] = float(u["stuck_t"]) + delta
				if float(u["stuck_t"]) > 1.2:
					u["reverse_t"] = 0.75
					u["stuck_t"] = 0.0
			else:
				u["stuck_t"] = 0.0
		u["last_pos"] = pos
		alive_units.append(u)
		GameManager.police_positions.append(car.global_position)

	_units = alive_units


func force_spawn_for_verify() -> void:
	if _units.is_empty():
		_spawn_police_unit()


func _clear_units() -> void:
	for u in _units:
		var car: CarController = u["car"]
		if is_instance_valid(car) and not car.is_player_driving:
			car.queue_free()
	_units.clear()
