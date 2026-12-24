class_name TrafficSystem
extends Node3D

## Drives synchronized 4x4 intersection traffic lights and lane-following AI vehicles.
## AI cars obey right-hand lanes, stop cleanly at red/yellow stop bars, keep safe spacing
## behind cars/obstacles (including the player car and on-foot player!), and wrap/turn smoothly.

enum Phase { NS_GREEN, NS_YELLOW, ALL_RED_1, EW_GREEN, EW_YELLOW, ALL_RED_2 }

var intersection_lights: Dictionary = {}
var phase: Phase = Phase.NS_GREEN
var phase_timer: float = CityLayout.LIGHT_GREEN_TIME
var ai_cars: Array[Dictionary] = []

const CAR_SPEED_MAX := 10.5     # ~38 km/h relaxed city cruise
const STOP_DIST := 11.8         # distance before intersection center to stop on red
const SAFE_GAP := 7.8           # bumper-to-bumper following distance

var rng := RandomNumberGenerator.new()


func setup(p_lights: Dictionary, p_car_scene: PackedScene, spawn_parent: Node3D) -> void:
	intersection_lights = p_lights
	GameManager.traffic_system = self
	rng.seed = 9001
	_apply_signal_colors()

	# Spawn 12 lively traffic cars circulating along closed rectangular lane loops!
	var routes := [
		# Loop A: around Central Park block (between -45 and +45)
		{"axis": "ew", "road": 45.0, "dir": 1.0, "pos": -85.0},
		{"axis": "ew", "road": 45.0, "dir": 1.0, "pos": 15.0},
		{"axis": "ew", "road": 45.0, "dir": -1.0, "pos": 82.0},
		{"axis": "ew", "road": -45.0, "dir": -1.0, "pos": 25.0},
		{"axis": "ew", "road": -45.0, "dir": 1.0, "pos": -90.0},
		{"axis": "ns", "road": 45.0, "dir": 1.0, "pos": -95.0},
		{"axis": "ns", "road": 45.0, "dir": -1.0, "pos": 95.0},
		{"axis": "ns", "road": -45.0, "dir": 1.0, "pos": -30.0},
		{"axis": "ns", "road": -45.0, "dir": -1.0, "pos": 75.0},
		# Outer boulevard cruisers
		{"axis": "ew", "road": 135.0, "dir": 1.0, "pos": -15.0},
		{"axis": "ew", "road": -135.0, "dir": -1.0, "pos": 45.0},
		{"axis": "ns", "road": 135.0, "dir": -1.0, "pos": 20.0},
	]
	var types := ["sedan", "suv", "hatchback", "taxi", "coupe", "pickup"]
	var paints := [
		Color(0.84, 0.86, 0.88), Color(0.16, 0.38, 0.64), Color(0.76, 0.22, 0.20),
		Color(0.95, 0.74, 0.12), Color(0.24, 0.28, 0.32), Color(0.22, 0.50, 0.42),
		Color(0.68, 0.28, 0.22), Color(0.42, 0.46, 0.52),
	]

	for i in routes.size():
		var r: Dictionary = routes[i]
		var car: CarController = p_car_scene.instantiate() as CarController
		var ctype: String = types[i % types.size()]
		var col: Color = Color(0.95, 0.74, 0.12) if ctype == "taxi" else paints[i % paints.size()]
		car.car_type = ctype
		car.paint_color = col
		car.is_ai = true
		car.name = "TrafficCar_%d" % i

		var p := _route_pos(r["axis"], r["road"], r["dir"], r["pos"])
		var yaw := _route_yaw(r["axis"], r["dir"])
		spawn_parent.add_child(car)
		car.global_position = p + Vector3(0, 0.42, 0)
		car.rotation = Vector3(0, yaw, 0)

		ai_cars.append({
			"car": car,
			"axis": r["axis"],
			"road": r["road"],
			"dir": r["dir"],
			"pos": r["pos"],
			"speed": CAR_SPEED_MAX * rng.randf_range(0.82, 1.08),
			"cur_speed": 0.0,
		})


func _route_pos(axis: String, road: float, dir: float, along: float) -> Vector3:
	var lo := CityLayout.LANE_OFFSET
	if axis == "ew":
		# Right-hand rule: +X (East) on road + lo, -X (West) on road - lo
		return Vector3(along, 0.0, road + (lo if dir > 0.0 else -lo))
	else:
		# Right-hand rule: +Z (South) on road - lo, -Z (North) on road + lo
		return Vector3(road + (-lo if dir > 0.0 else lo), 0.0, along)


func _route_yaw(axis: String, dir: float) -> float:
	# Car forward is -Z
	if axis == "ew":
		return -PI * 0.5 if dir > 0.0 else PI * 0.5
	else:
		return PI if dir > 0.0 else 0.0


func _process(delta: float) -> void:
	_update_signals(delta)
	_update_ai_cars(delta)


func _update_signals(delta: float) -> void:
	phase_timer -= delta
	if phase_timer <= 0.0:
		match phase:
			Phase.NS_GREEN:
				phase = Phase.NS_YELLOW
				phase_timer = CityLayout.LIGHT_YELLOW_TIME
			Phase.NS_YELLOW:
				phase = Phase.ALL_RED_1
				phase_timer = CityLayout.LIGHT_ALL_RED_TIME
			Phase.ALL_RED_1:
				phase = Phase.EW_GREEN
				phase_timer = CityLayout.LIGHT_GREEN_TIME
			Phase.EW_GREEN:
				phase = Phase.EW_YELLOW
				phase_timer = CityLayout.LIGHT_YELLOW_TIME
			Phase.EW_YELLOW:
				phase = Phase.ALL_RED_2
				phase_timer = CityLayout.LIGHT_ALL_RED_TIME
			Phase.ALL_RED_2:
				phase = Phase.NS_GREEN
				phase_timer = CityLayout.LIGHT_GREEN_TIME
		_apply_signal_colors()


func _apply_signal_colors() -> void:
	for key in intersection_lights:
		var d: Dictionary = intersection_lights[key]
		var ns_g := phase == Phase.NS_GREEN
		var ns_y := phase == Phase.NS_YELLOW
		var ns_r := not ns_g and not ns_y
		var ew_g := phase == Phase.EW_GREEN
		var ew_y := phase == Phase.EW_YELLOW
		var ew_r := not ew_g and not ew_y
		d["ns_r"].emission_energy_multiplier = 4.2 if ns_r else 0.08
		d["ns_y"].emission_energy_multiplier = 4.2 if ns_y else 0.08
		d["ns_g"].emission_energy_multiplier = 4.2 if ns_g else 0.08
		d["ew_r"].emission_energy_multiplier = 4.2 if ew_r else 0.08
		d["ew_y"].emission_energy_multiplier = 4.2 if ew_y else 0.08
		d["ew_g"].emission_energy_multiplier = 4.2 if ew_g else 0.08


func _is_green(axis: String) -> bool:
	if axis == "ns":
		return phase == Phase.NS_GREEN
	return phase == Phase.EW_GREEN


func _update_ai_cars(delta: float) -> void:
	GameManager.traffic_positions.clear()
	var focus_pos := GameManager.get_player_focus_pos()

	for entry in ai_cars:
		var car: CarController = entry["car"]
		if not is_instance_valid(car):
			continue
		# If player hijacked this car, release it from AI control permanently!
		if car.is_player_driving or not car.is_ai:
			entry["car"] = null
			continue

		var axis: String = entry["axis"]
		var road: float = entry["road"]
		var dir: float = entry["dir"]
		var pos: float = entry["pos"]
		var target_spd: float = entry["speed"]

		# 1. Check upcoming red/yellow signal stop line
		if not _is_green(axis):
			for inter in CityLayout.ROAD_CENTERS:
				var dist_to_center := (inter - pos) * dir
				if dist_to_center > STOP_DIST - 2.0 and dist_to_center < STOP_DIST + 9.0:
					target_spd = 0.0
					break

		# 2. Check obstacle ahead (other vehicles + player on foot)
		var world_p := car.global_position
		var fwd := Vector3(dir, 0, 0) if axis == "ew" else Vector3(0, 0, dir)
		for other in GameManager.cars:
			if other == car or not is_instance_valid(other):
				continue
			var rel := other.global_position - world_p
			var fwd_d := rel.dot(fwd)
			var lat_d := absf(rel.dot(Vector3(-fwd.z, 0, fwd.x)))
			if fwd_d > 1.0 and fwd_d < SAFE_GAP + 3.0 and lat_d < 2.2:
				target_spd = 0.0
				break
		if GameManager.active_car == null and focus_pos.distance_to(world_p) < 12.0:
			var rel_p := focus_pos - world_p
			var fp_d := rel_p.dot(fwd)
			var lp_d := absf(rel_p.dot(Vector3(-fwd.z, 0, fwd.x)))
			if fp_d > 0.5 and fp_d < 8.5 and lp_d < 2.2:
				target_spd = 0.0

		# 3. Turn cleanly at grid boundary (±135 m) to keep looping around the district!
		if pos * dir > 134.8:
			# Right turn onto perpendicular perimeter road
			if axis == "ew":
				var new_road := 135.0 if dir > 0.0 else -135.0
				var new_dir := -1.0 if road > 0.0 else 1.0
				entry["axis"] = "ns"
				entry["road"] = new_road
				entry["dir"] = new_dir
				entry["pos"] = road
			else:
				var new_road := -135.0 if dir > 0.0 else 135.0
				var new_dir := -1.0 if road > 0.0 else 1.0
				entry["axis"] = "ew"
				entry["road"] = new_road
				entry["dir"] = new_dir
				entry["pos"] = road
			axis = entry["axis"]
			road = entry["road"]
			dir = entry["dir"]
			pos = entry["pos"]

		# 4. Smooth acceleration / braking
		var cur_spd: float = entry["cur_speed"]
		var rate := 10.0 if target_spd < cur_spd else 5.2
		cur_spd = move_toward(cur_spd, target_spd, rate * delta)
		entry["cur_speed"] = cur_spd

		pos += dir * cur_spd * delta
		entry["pos"] = pos

		var target_world := _route_pos(axis, road, dir, pos) + Vector3(0, 0.42, 0)
		var target_yaw := _route_yaw(axis, dir)

		car.ai_drive_step(target_world, target_yaw, cur_spd, target_spd < 0.5, delta)
		GameManager.traffic_positions.append(target_world)
