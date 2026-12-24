class_name MissionSystem
extends Node3D

## Interactive Phase 2 gameplay loop:
## 1) 6 Collectible Golden Briefcases hidden in alleys & park gazebo (+$100 each)
## 2) Solmar Fuel Drive-Through Repair & Refuel Bay (auto-repairs vehicle under canopy)
## 3) Repeatable "Coastal Courier" Checkpoint Race (5 checkpoints across the district, +$350!)

var _pickups: Array[Dictionary] = []
var _beacon: Node3D
var _mission_start_pos := Vector3(14.0, CityLayout.SIDEWALK_Y, 36.5)
var _mission_active: bool = false
var _checkpoints: Array[Vector3] = [
	Vector3(0.0, 0.2, 86.0),     # 1. Solmar Fuel canopy!
	Vector3(-88.0, 0.2, 45.0),   # 2. West Boulevard
	Vector3(-90.0, 0.2, 2.0),    # 3. Open Parking Lot
	Vector3(45.0, 0.2, -45.0),   # 4. North-East Intersection
	Vector3(0.0, 0.2, 45.0),     # 5. Return to Central Park Avenue
]
var _cp_idx: int = 0
var _cp_timer: float = 0.0
var _fuel_cd: float = 0.0
var _bob_t: float = 0.0


func setup() -> void:
	_spawn_briefcases()
	_build_mission_beacon()
	GameManager.mission_active = false
	GameManager.mission_text = "Find cyan beacon for Courier Run"


func _spawn_briefcases() -> void:
	var spots := [
		Vector3(17.5, CityLayout.SIDEWALK_Y + 0.85, -17.5),   # Central Park gazebo
		Vector3(-90.0, CityLayout.SIDEWALK_Y + 0.85, -90.0),  # NW Block cross alley
		Vector3(90.0, CityLayout.SIDEWALK_Y + 0.85, -90.0),   # NE Block cross alley
		Vector3(90.0, CityLayout.SIDEWALK_Y + 0.85, 0.0),     # East Boutique T-alley
		Vector3(-90.0, CityLayout.SIDEWALK_Y + 0.85, 90.0),   # SW Block alley
		Vector3(90.0, CityLayout.SIDEWALK_Y + 0.85, 90.0),    # SE Block alley
	]
	var mat_gold := StandardMaterial3D.new()
	mat_gold.albedo_color = Color(1.0, 0.82, 0.22)
	mat_gold.metallic = 0.82
	mat_gold.roughness = 0.22
	mat_gold.emission_enabled = true
	mat_gold.emission = Color(1.0, 0.72, 0.16)
	mat_gold.emission_energy_multiplier = 1.6

	var case_mesh := BoxMesh.new()
	case_mesh.size = Vector3(0.68, 0.44, 0.20)
	var handle_mesh := BoxMesh.new()
	handle_mesh.size = Vector3(0.24, 0.08, 0.08)

	for i in spots.size():
		var holder := Node3D.new()
		holder.position = spots[i]
		var body := MeshInstance3D.new()
		body.mesh = case_mesh
		body.material_override = mat_gold
		holder.add_child(body)
		var hdl := MeshInstance3D.new()
		hdl.mesh = handle_mesh
		hdl.position = Vector3(0, 0.26, 0)
		hdl.material_override = mat_gold
		holder.add_child(hdl)
		add_child(holder)
		_pickups.append({"node": holder, "base_y": spots[i].y, "collected": false})


func _build_mission_beacon() -> void:
	_beacon = Node3D.new()
	_beacon.position = _mission_start_pos

	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.6
	cyl.bottom_radius = 2.6
	cyl.height = 14.0
	cyl.radial_segments = 16
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.90, 1.0, 0.24)
	mat.emission_enabled = true
	mat.emission = Color(0.18, 0.88, 1.0)
	mat.emission_energy_multiplier = 1.8
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.position = Vector3(0, 7.0, 0)
	mi.material_override = mat
	_beacon.add_child(mi)

	var ring := CylinderMesh.new()
	ring.top_radius = 3.2
	ring.bottom_radius = 3.2
	ring.height = 0.16
	ring.radial_segments = 20
	var rmi := MeshInstance3D.new()
	rmi.mesh = ring
	rmi.position = Vector3(0, 0.12, 0)
	rmi.material_override = mat
	_beacon.add_child(rmi)

	add_child(_beacon)


func _process(delta: float) -> void:
	_bob_t += delta
	var focus := GameManager.get_player_focus_pos()

	# 1. Animate & check alley briefcases
	GameManager.pickup_positions.clear()
	for pk in _pickups:
		if pk["collected"]:
			continue
		var n: Node3D = pk["node"]
		n.rotation.y += delta * 2.1
		n.position.y = float(pk["base_y"]) + sin(_bob_t * 3.0) * 0.16
		GameManager.pickup_positions.append(n.position)
		if focus.distance_to(n.position) < 2.6:
			pk["collected"] = true
			n.visible = false
			GameManager.add_money(100)
			GameManager.notification_posted.emit("Stash Collected! +$100")
			if GameManager.audio:
				GameManager.audio.play_pickup()

	# 2. Interactive Solmar Fuel canopy repair/refuel bay
	_fuel_cd = maxf(0.0, _fuel_cd - delta)
	if GameManager.active_car and _fuel_cd <= 0.0:
		var cp := GameManager.active_car.global_position
		if cp.x > -18.0 and cp.x < 10.0 and cp.z > 78.0 and cp.z < 94.0:
			if GameManager.active_car.health < 99.0:
				GameManager.active_car.health = 100.0
				GameManager.health = GameManager.max_health
				GameManager.state_changed.emit()
				GameManager.notification_posted.emit("Solmar Fuel: Vehicle Repaired & Refueled!")
				if GameManager.audio:
					GameManager.audio.play_pickup()
				_fuel_cd = 6.0

	# 3. Coastal Courier checkpoint mission
	if not _mission_active:
		_beacon.position = _mission_start_pos
		GameManager.mission_checkpoint = _mission_start_pos
		GameManager.mission_active = false
		if focus.distance_to(_mission_start_pos) < 3.6:
			_mission_active = true
			_cp_idx = 0
			_cp_timer = 75.0
			GameManager.mission_active = true
			GameManager.mission_text = "Courier Run: Checkpoint 1/%d" % _checkpoints.size()
			GameManager.notification_posted.emit("Coastal Courier started! Hit all 5 checkpoints!")
			if GameManager.audio:
				GameManager.audio.play_pickup()
	else:
		_cp_timer -= delta
		var goal: Vector3 = _checkpoints[_cp_idx]
		_beacon.position = goal
		GameManager.mission_checkpoint = goal
		GameManager.mission_timer = maxf(0.0, _cp_timer)
		GameManager.mission_text = "Courier %d/%d  •  %ds" % [_cp_idx + 1, _checkpoints.size(), int(ceil(_cp_timer))]
		if focus.distance_to(goal) < 5.5:
			_cp_idx += 1
			if GameManager.audio:
				GameManager.audio.play_pickup()
			if _cp_idx >= _checkpoints.size():
				_mission_active = false
				GameManager.mission_active = false
				GameManager.mission_text = "Courier Complete! +$350"
				GameManager.add_money(350)
				GameManager.notification_posted.emit("Courier Run Complete! +$350")
			else:
				GameManager.notification_posted.emit("Checkpoint %d/%d!" % [_cp_idx, _checkpoints.size()])
		elif _cp_timer <= 0.0:
			_mission_active = false
			GameManager.mission_active = false
			GameManager.mission_text = "Time up! Return to cyan beacon"
			GameManager.notification_posted.emit("Courier Run Failed — Time Up!")
