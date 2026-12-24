class_name PedestrianSystem
extends Node3D

## Spawns lively sidewalk & park pedestrians with rounded articulated bodies and varied outfits.
## Pedestrians walk along sidewalks, dodge/flee when a fast car approaches, and tumble on impact
## (raising wanted stars and notifying PoliceSystem!).

const PED_COUNT := 28
const RESPAWN_DELAY := 6.0

var _peds: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

const SHIRT_COLORS := [
	Color(0.84, 0.30, 0.28), Color(0.24, 0.56, 0.78), Color(0.92, 0.78, 0.26),
	Color(0.32, 0.66, 0.42), Color(0.86, 0.52, 0.24), Color(0.58, 0.38, 0.70),
	Color(0.92, 0.90, 0.86), Color(0.20, 0.24, 0.30), Color(0.88, 0.42, 0.58),
]
const PANTS_COLORS := [
	Color(0.16, 0.19, 0.26), Color(0.26, 0.24, 0.22), Color(0.34, 0.38, 0.44),
	Color(0.46, 0.38, 0.28), Color(0.14, 0.14, 0.16),
]
const SKIN_COLORS := [
	Color(0.90, 0.74, 0.62), Color(0.80, 0.60, 0.46), Color(0.62, 0.44, 0.32),
	Color(0.42, 0.28, 0.20),
]
const HAIR_COLORS := [
	Color(0.10, 0.08, 0.07), Color(0.28, 0.18, 0.10), Color(0.52, 0.38, 0.20),
	Color(0.40, 0.40, 0.42),
]


func setup() -> void:
	_rng.seed = 77712
	var sy := CityLayout.SIDEWALK_Y

	# Build closed sidewalk patrol segments along interior avenues & park walkways
	var paths: Array = []
	for r: float in [-45.0, 45.0]:
		for side: float in [-1.0, 1.0]:
			paths.append({"axis": "ew", "fixed": r + side * 9.0, "min": -120.0, "max": 120.0})
			paths.append({"axis": "ns", "fixed": r + side * 9.0, "min": -120.0, "max": 120.0})
	# Central Park interior walkway patrols
	paths.append({"axis": "ew", "fixed": 0.0, "min": -28.0, "max": 28.0})
	paths.append({"axis": "ns", "fixed": 0.0, "min": -28.0, "max": 28.0})

	for i in PED_COUNT:
		var seg: Dictionary = paths[i % paths.size()]
		var dir := 1.0 if (i % 2 == 0) else -1.0
		var along := _rng.randf_range(float(seg["min"]) + 8.0, float(seg["max"]) - 8.0)
		var pos := _seg_pos(seg["axis"], seg["fixed"], along, sy)
		var rig := _build_ped_rig(i)
		rig["root"].position = pos
		add_child(rig["root"])

		_peds.append({
			"rig": rig,
			"axis": seg["axis"],
			"fixed": float(seg["fixed"]),
			"min": float(seg["min"]),
			"max": float(seg["max"]),
			"along": along,
			"dir": dir,
			"base_spd": _rng.randf_range(1.25, 1.85),
			"phase": _rng.randf() * TAU,
			"state": "walk",     # walk, flee, down
			"timer": 0.0,
			"vel": Vector3.ZERO,
			"flee_offset": 0.0,
		})


func _seg_pos(axis: String, fixed: float, along: float, y: float) -> Vector3:
	if axis == "ew":
		return Vector3(along, y, fixed)
	return Vector3(fixed, y, along)


func _build_ped_rig(seed_i: int) -> Dictionary:
	var root := Node3D.new()
	root.name = "Ped_%d" % seed_i

	# Real rigged & animated CC0 human (CesiumMan.glb) with varied clothing tint!
	if ResourceLoader.exists("res://assets/models/cc0/cesium_man.glb"):
		var cm_sc := load("res://assets/models/cc0/cesium_man.glb") as PackedScene
		var inst := cm_sc.instantiate() as Node3D
		var sc := _rng.randf_range(1.08, 1.22)
		inst.scale = Vector3(sc, sc, sc)
		# Tint varied muted civilian clothing so pedestrians aren't identical bright white
		_tint_ped_meshes(inst, SHIRT_COLORS[_rng.randi() % SHIRT_COLORS.size()])
		root.add_child(inst)
		var ap := _find_ap(inst)
		if ap and ap.has_animation("Animation"):
			var anim := ap.get_animation("Animation")
			anim.loop_mode = Animation.LOOP_LINEAR
			ap.play("Animation")
			ap.speed_scale = _rng.randf_range(0.85, 1.2)
		return {"root": root, "ap": ap, "arm_l": null, "arm_r": null, "leg_l": null, "leg_r": null}

	var mat_skin := _mat(SKIN_COLORS[_rng.randi() % SKIN_COLORS.size()], 0.72)
	var mat_shirt := _mat(SHIRT_COLORS[_rng.randi() % SHIRT_COLORS.size()], 0.78)
	var mat_pants := _mat(PANTS_COLORS[_rng.randi() % PANTS_COLORS.size()], 0.85)
	var mat_hair := _mat(HAIR_COLORS[_rng.randi() % HAIR_COLORS.size()], 0.86)
	var mat_shoe := _mat(Color(0.22, 0.22, 0.24), 0.70)
	var h_scale := _rng.randf_range(0.92, 1.07)
	root.scale = Vector3(h_scale, h_scale, h_scale)

	# Torso & head
	_cap(root, Vector3(0, 1.15, 0), 0.17, 0.52, mat_shirt, Vector3(1.1, 1.0, 0.72))
	_sph(root, Vector3(0, 1.60, 0), Vector3(0.125, 0.145, 0.13), mat_skin)
	_sph(root, Vector3(0, 1.66, 0.02), Vector3(0.13, 0.095, 0.135), mat_hair)

	# Limbs
	var arm_l := Node3D.new(); arm_l.position = Vector3(-0.24, 1.34, 0); root.add_child(arm_l)
	_cap(arm_l, Vector3(0, -0.20, 0), 0.058, 0.42, mat_shirt)
	_sph(arm_l, Vector3(0, -0.44, 0), Vector3(0.05, 0.055, 0.05), mat_skin)

	var arm_r := Node3D.new(); arm_r.position = Vector3(0.24, 1.34, 0); root.add_child(arm_r)
	_cap(arm_r, Vector3(0, -0.20, 0), 0.058, 0.42, mat_shirt)
	_sph(arm_r, Vector3(0, -0.44, 0), Vector3(0.05, 0.055, 0.05), mat_skin)

	var leg_l := Node3D.new(); leg_l.position = Vector3(-0.10, 0.86, 0); root.add_child(leg_l)
	_cap(leg_l, Vector3(0, -0.39, 0), 0.075, 0.78, mat_pants)
	_cap(leg_l, Vector3(0, -0.80, -0.04), 0.065, 0.22, mat_shoe, Vector3(1.0, 0.65, 1.0), Vector3(PI * 0.5, 0, 0))

	var leg_r := Node3D.new(); leg_r.position = Vector3(0.10, 0.86, 0); root.add_child(leg_r)
	_cap(leg_r, Vector3(0, -0.39, 0), 0.075, 0.78, mat_pants)
	_cap(leg_r, Vector3(0, -0.80, -0.04), 0.065, 0.22, mat_shoe, Vector3(1.0, 0.65, 1.0), Vector3(PI * 0.5, 0, 0))

	return {"root": root, "arm_l": arm_l, "arm_r": arm_r, "leg_l": leg_l, "leg_r": leg_r}


func _process(delta: float) -> void:
	GameManager.ped_positions.clear()
	var active_car := GameManager.active_car
	var sy := CityLayout.SIDEWALK_Y

	for p in _peds:
		var rig: Dictionary = p["rig"]
		var node: Node3D = rig["root"]
		var state: String = p["state"]

		if state == "down":
			p["timer"] = float(p["timer"]) - delta
			var v: Vector3 = p["vel"]
			node.position += v * delta
			v.x = move_toward(v.x, 0.0, 8.0 * delta)
			v.z = move_toward(v.z, 0.0, 8.0 * delta)
			v.y = maxf(-12.0, v.y - 18.0 * delta)
			if node.position.y < sy + 0.16:
				node.position.y = sy + 0.16
				v.y = 0.0
			p["vel"] = v
			node.rotation.x = lerpf(node.rotation.x, PI * 0.5, 10.0 * delta)
			if float(p["timer"]) <= 0.0:
				p["state"] = "walk"
				node.rotation.x = 0.0
				p["flee_offset"] = 0.0
				node.position = _seg_pos(p["axis"], p["fixed"], p["along"], sy)
			continue

		var pos := node.position
		var hit_car: CarController = null
		var flee_vec := Vector3.ZERO

		# Check proximity to moving player/traffic car
		for car in GameManager.cars:
			if not is_instance_valid(car):
				continue
			if car.speed_kmh < 4.5 and car != active_car:
				continue
			var d := pos.distance_to(car.global_position)
			if d < 2.25 and car.speed_kmh > 8.0:
				hit_car = car
				break
			elif d < 7.5 and car.speed_kmh > 10.0:
				var away := pos - car.global_position
				away.y = 0.0
				if away.length_squared() > 0.01:
					flee_vec += away.normalized()

		if hit_car:
			var push_dir := (pos - hit_car.global_position)
			push_dir.y = 0.0
			if push_dir.length_squared() < 0.01:
				push_dir = -hit_car.global_transform.basis.z
			push_dir = push_dir.normalized()
			p["state"] = "down"
			p["timer"] = RESPAWN_DELAY
			p["vel"] = push_dir * clampf(hit_car.speed_kmh * 0.25, 5.0, 12.0) + Vector3(0, 5.2, 0)
			if hit_car == active_car:
				GameManager.trigger_crime(1)
				GameManager.notification_posted.emit("Hit pedestrian! Wanted +1 ★")
				if GameManager.audio:
					GameManager.audio.play_impact(0.7)
			continue

		var axis: String = p["axis"]
		var along: float = p["along"]
		var dir: float = p["dir"]
		var spd: float = p["base_spd"]

		if flee_vec.length_squared() > 0.01:
			state = "flee"
			p["state"] = "flee"
			p["timer"] = 1.6
			spd = 4.9
			var perp := Vector3(0, 0, 1) if axis == "ew" else Vector3(1, 0, 0)
			var side_sign := signf(flee_vec.dot(perp))
			if side_sign == 0.0:
				side_sign = 1.0
			p["flee_offset"] = clampf(float(p["flee_offset"]) + side_sign * 2.8 * delta, -1.6, 1.6)
		elif state == "flee":
			p["timer"] = float(p["timer"]) - delta
			spd = 4.2
			if float(p["timer"]) <= 0.0:
				p["state"] = "walk"
		else:
			p["flee_offset"] = move_toward(float(p["flee_offset"]), 0.0, 0.9 * delta)

		along += dir * spd * delta
		if along > float(p["max"]):
			along = float(p["max"])
			dir = -1.0
		elif along < float(p["min"]):
			along = float(p["min"])
			dir = 1.0
		p["along"] = along
		p["dir"] = dir

		var base_p := _seg_pos(axis, p["fixed"], along, sy)
		if axis == "ew":
			base_p.z += float(p["flee_offset"])
			node.rotation.y = -PI * 0.5 if dir > 0.0 else PI * 0.5
		else:
			base_p.x += float(p["flee_offset"])
			node.rotation.y = PI if dir > 0.0 else 0.0
		node.position = base_p

		# Walk/run animation (real AnimationPlayer on CesiumMan.glb or procedural limb fallback)
		var ap: AnimationPlayer = rig.get("ap")
		if ap:
			ap.speed_scale = 2.0 if state == "flee" else 1.0
		elif rig["leg_l"]:
			var freq := 12.0 if state == "flee" else 6.8
			var ph := float(p["phase"]) + delta * freq
			p["phase"] = ph
			var amp := 0.82 if state == "flee" else 0.48
			rig["leg_l"].rotation.x = sin(ph) * amp
			rig["leg_r"].rotation.x = -sin(ph) * amp
			rig["arm_l"].rotation.x = -sin(ph) * amp * 0.85
			rig["arm_r"].rotation.x = sin(ph) * amp * 0.85

		GameManager.ped_positions.append(base_p)


func _find_ap(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for ch in node.get_children():
		var r := _find_ap(ch)
		if r:
			return r
	return null


func _tint_ped_meshes(node: Node, col: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for i in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(i)
				if m is StandardMaterial3D:
					var dm := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					dm.albedo_color = col.darkened(0.08)
					dm.roughness = 0.85
					mi.set_surface_override_material(i, dm)
	for ch in node.get_children():
		_tint_ped_meshes(ch, col)


func _cap(parent: Node3D, pos: Vector3, r: float, h: float, mat: Material, scl: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO) -> void:
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = maxf(h, r * 2.0 + 0.01)
	cm.radial_segments = 8
	cm.rings = 3
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _sph(parent: Node3D, pos: Vector3, radii: Vector3, mat: Material) -> void:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 8
	sm.rings = 4
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.position = pos
	mi.scale = radii
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m
