class_name PropsBuilder
extends Node3D

## Populates every street, corner, park, and block perimeter with dense urban props:
## - Street lamps (emissive heads, fake additive ground light pools, pooled dynamic OmniLight3Ds)
## - Traffic light cantilevered gantries at all 16 intersections (returned to TrafficSystem!)
## - Bus stops (shelter, glass, bench, timetable pole)
## - Benches, trash bins, fire hydrants, street-name signs, STOP & 35 signs, planter boxes
## - Coastal palm trees (curved ringed trunk + arched alpha-masked fronds w/ wind shader)
## - Broadleaf street & park trees (branching trunk + clustered AO canopy w/ wind shader)
## - Curb-parked car spawn transforms (avoiding crosswalks, intersections, bus stops, and starter car)

var assets: AssetLibrary
var day_night: DayNightController
var rng := RandomNumberGenerator.new()

# Key = "ix_iz" intersection index, Value = { "ns_red": [MeshInstance3D], ... }
var intersection_lights: Dictionary = {}
var parked_car_spawns: Array[Dictionary] = []

var st_pole: SurfaceTool
var st_pole_dark: SurfaceTool
var st_lamp_bulb: SurfaceTool
var st_bench_wood: SurfaceTool
var st_trash: SurfaceTool
var st_hydrant: SurfaceTool
var st_sign_red: SurfaceTool
var st_sign_white: SurfaceTool
var st_sign_green: SurfaceTool
var st_bus_glass: SurfaceTool
var st_trunk_palm: SurfaceTool
var st_trunk_tree: SurfaceTool
var st_palm_fronds: SurfaceTool
var st_tree_leaves: SurfaceTool
var st_planter: SurfaceTool

# Real Poly Haven photogrammetry CC0 props
var _sc_bench: PackedScene
var _sc_trash: PackedScene
var _sc_hydrant: PackedScene
var _sc_planter: PackedScene
var _sc_lamp_park: PackedScene
var _sc_barrier: PackedScene
var _sc_palm: PackedScene
var _sc_oak: PackedScene
var _sc_bus_stop: PackedScene
var _sc_newsbox: PackedScene


func build(p_assets: AssetLibrary, p_day_night: DayNightController) -> void:
	assets = p_assets
	day_night = p_day_night
	rng.seed = 20261224

	_sc_bench = load("res://assets/models/painted_wooden_bench/painted_wooden_bench.gltf") as PackedScene
	_sc_trash = load("res://assets/models/metal_trash_can/metal_trash_can.gltf") as PackedScene
	_sc_hydrant = load("res://assets/models/fire_hydrant/fire_hydrant.gltf") as PackedScene
	_sc_planter = load("res://assets/models/planter_box_01/planter_box_01.gltf") as PackedScene
	_sc_lamp_park = load("res://assets/models/street_lamp_01/street_lamp_01.gltf") as PackedScene
	_sc_barrier = load("res://assets/models/concrete_road_barrier/concrete_road_barrier.gltf") as PackedScene
	_sc_palm = load("res://assets/models/cc0/palm_tree.glb") as PackedScene
	# Keep our crisp branching alpha-cutout broadleaf trees (oak_tree.glb looked overly bulbous)
	_sc_oak = null
	_sc_bus_stop = load("res://assets/models/cc0/bus_stop.glb") as PackedScene
	_sc_newsbox = load("res://assets/models/cc0/newsbox.glb") as PackedScene

	st_pole = MeshUtils.start_st()
	st_pole_dark = MeshUtils.start_st()
	st_lamp_bulb = MeshUtils.start_st()
	st_bench_wood = MeshUtils.start_st()
	st_trash = MeshUtils.start_st()
	st_hydrant = MeshUtils.start_st()
	st_sign_red = MeshUtils.start_st()
	st_sign_white = MeshUtils.start_st()
	st_sign_green = MeshUtils.start_st()
	st_bus_glass = MeshUtils.start_st()
	st_trunk_palm = MeshUtils.start_st()
	st_trunk_tree = MeshUtils.start_st()
	st_palm_fronds = MeshUtils.start_st()
	st_tree_leaves = MeshUtils.start_st()
	st_planter = MeshUtils.start_st()

	var lamp_bulb_mat := assets.make_simple_mat("lamp_bulb", Color(1.0, 0.92, 0.72), 0.2, 0.0, Color(1.0, 0.84, 0.50), 0.4)
	var lamp_pool_mat := assets.make_light_pool_mat()
	day_night.lamp_bulb_mat = lamp_bulb_mat
	day_night.lamp_pool_mat = lamp_pool_mat
	var shadow_mat := assets.make_contact_shadow_mat()

	_build_traffic_lights()
	_build_street_lamps_and_furniture(lamp_pool_mat, shadow_mat)
	_build_park_trees(shadow_mat)
	_build_park_photogrammetry_props()
	_build_bus_stops(shadow_mat)
	_build_road_barriers()
	_compute_parked_car_spawns()

	# Commit batched prop meshes
	var mat_pole := assets.make_simple_mat("prop_pole", Color(0.56, 0.59, 0.62), 0.42, 0.72)
	var mat_dark := assets.make_simple_mat("prop_dark_metal", Color(0.16, 0.18, 0.21), 0.46, 0.68)
	var mat_wood := assets.make_pbr_mat("prop_wood", "wood_planks", Color(0.76, 0.58, 0.42), 0.6, 0.8)
	var mat_trash := assets.make_simple_mat("prop_trash", Color(0.20, 0.34, 0.28), 0.52, 0.45)
	var mat_hydrant := assets.make_simple_mat("prop_hydrant", Color(0.84, 0.16, 0.14), 0.36, 0.28)
	var mat_red := assets.make_simple_mat("prop_sign_red", Color(0.82, 0.14, 0.14), 0.48, 0.1)
	var mat_white := assets.make_simple_mat("prop_sign_white", Color(0.92, 0.92, 0.90), 0.5, 0.1)
	var mat_green := assets.make_simple_mat("prop_sign_green", Color(0.10, 0.46, 0.26), 0.5, 0.1)
	var mat_glass := StandardMaterial3D.new()
	mat_glass.albedo_color = Color(0.55, 0.76, 0.88, 0.35)
	mat_glass.roughness = 0.08
	mat_glass.metallic = 0.4
	mat_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mat_palm_trunk := assets.make_pbr_mat("palm_trunk", "wood_planks", Color(0.58, 0.48, 0.38), 0.9, 0.92)
	var mat_tree_trunk := assets.make_pbr_mat("tree_trunk", "wood_planks", Color(0.42, 0.32, 0.24), 0.9, 0.94)
	var mat_palm_leaf := assets.make_foliage_mat("palm_leaf", Color(0.16, 0.36, 0.14), Color(0.34, 0.54, 0.18), true)
	var mat_tree_leaf := assets.make_foliage_mat("tree_leaf", Color(0.12, 0.30, 0.12), Color(0.30, 0.48, 0.16), false)
	var mat_planter := assets.make_pbr_mat("planter", "concrete_pavement", Color(0.76, 0.72, 0.66), 0.5, 0.88)

	add_child(MeshUtils.make_mesh_instance(st_pole, mat_pole, "StreetPoles", true))
	add_child(MeshUtils.make_mesh_instance(st_pole_dark, mat_dark, "DarkMetalProps", true))
	add_child(MeshUtils.make_mesh_instance(st_lamp_bulb, lamp_bulb_mat, "StreetLampBulbs", false))
	if not _sc_bench:
		add_child(MeshUtils.make_mesh_instance(st_bench_wood, mat_wood, "StreetBenchesWood", true))
	if not _sc_trash:
		add_child(MeshUtils.make_mesh_instance(st_trash, mat_trash, "TrashBins", true))
	if not _sc_hydrant:
		add_child(MeshUtils.make_mesh_instance(st_hydrant, mat_hydrant, "FireHydrants", true))
	add_child(MeshUtils.make_mesh_instance(st_sign_red, mat_red, "SignsRed", false))
	add_child(MeshUtils.make_mesh_instance(st_sign_white, mat_white, "SignsWhite", false))
	add_child(MeshUtils.make_mesh_instance(st_sign_green, mat_green, "SignsGreen", false))
	if not _sc_bus_stop:
		add_child(MeshUtils.make_mesh_instance(st_bus_glass, mat_glass, "BusStopGlass", false))
	if not _sc_palm:
		add_child(MeshUtils.make_mesh_instance(st_trunk_palm, mat_palm_trunk, "PalmTrunks", true))
		add_child(MeshUtils.make_mesh_instance(st_palm_fronds, mat_palm_leaf, "PalmFronds", true))
	if not _sc_oak:
		add_child(MeshUtils.make_mesh_instance(st_trunk_tree, mat_tree_trunk, "TreeTrunks", true))
		add_child(MeshUtils.make_mesh_instance(st_tree_leaves, mat_tree_leaf, "TreeLeaves", true))
		add_child(MeshUtils.make_mesh_instance(st_planter, mat_planter, "PlanterBoxes", true))


func _build_traffic_lights() -> void:
	# Shared lens geometry
	var lens_mesh := SphereMesh.new()
	lens_mesh.radius = 0.16
	lens_mesh.height = 0.32
	lens_mesh.radial_segments = 8
	lens_mesh.rings = 4

	var sy := CityLayout.SIDEWALK_Y
	for ix in CityLayout.ROAD_CENTERS.size():
		var rx := CityLayout.ROAD_CENTERS[ix]
		for iz in CityLayout.ROAD_CENTERS.size():
			var rz := CityLayout.ROAD_CENTERS[iz]
			var key := "%d_%d" % [ix, iz]
			# Individual per-intersection materials so alternating intersections stay interesting
			var ns_r := _make_lens_mat(Color(1.0, 0.16, 0.12))
			var ns_y := _make_lens_mat(Color(1.0, 0.78, 0.14))
			var ns_g := _make_lens_mat(Color(0.16, 0.96, 0.36))
			var ew_r := _make_lens_mat(Color(1.0, 0.16, 0.12))
			var ew_y := _make_lens_mat(Color(1.0, 0.78, 0.14))
			var ew_g := _make_lens_mat(Color(0.16, 0.96, 0.36))

			intersection_lights[key] = {
				"ns_r": ns_r, "ns_y": ns_y, "ns_g": ns_g,
				"ew_r": ew_r, "ew_y": ew_y, "ew_g": ew_g,
			}

			# Diagonal corner pair: NW controls SB & EB? Place 2 mast arms diagonally (NE and SW corners)
			# so approaching cars from all 4 directions see a glowing overhead signal head!
			var corners := [
				{"off": Vector3(-7.9, 0, -7.9), "arm_dir": Vector3(1, 0, 0), "group": "ns", "face": Vector3(0, 0, 1)},
				{"off": Vector3(7.9, 0, 7.9), "arm_dir": Vector3(-1, 0, 0), "group": "ns", "face": Vector3(0, 0, -1)},
				{"off": Vector3(7.9, 0, -7.9), "arm_dir": Vector3(0, 0, 1), "group": "ew", "face": Vector3(-1, 0, 0)},
				{"off": Vector3(-7.9, 0, 7.9), "arm_dir": Vector3(0, 0, -1), "group": "ew", "face": Vector3(1, 0, 0)},
			]
			for cn: Dictionary in corners:
				var off_v: Vector3 = cn["off"]
				var p: Vector3 = Vector3(rx, sy, rz) + off_v
				var ad: Vector3 = cn["arm_dir"]
				MeshUtils.add_cylinder(st_pole_dark, p, 0.13, 0.09, 5.8, 8)
				var arm_c: Vector3 = p + ad * 2.5 + Vector3(0, 5.45, 0)
				var arm_size := Vector3(5.0, 0.16, 0.16) if absf(ad.x) > 0.5 else Vector3(0.16, 0.16, 5.0)
				MeshUtils.add_box(st_pole_dark, arm_c, arm_size)
				# Signal housing hanging below arm
				var head_p: Vector3 = p + ad * 4.5 + Vector3(0, 4.95, 0)
				MeshUtils.add_box(st_pole_dark, head_p, Vector3(0.46, 1.24, 0.40))
				# 3 stacked lenses facing oncoming lane
				var fc: Vector3 = cn["face"]
				var is_ns: bool = cn["group"] == "ns"
				var mats := [ns_r, ns_y, ns_g] if is_ns else [ew_r, ew_y, ew_g]
				for li in 3:
					var mi := MeshInstance3D.new()
					mi.mesh = lens_mesh
					mi.material_override = mats[li]
					mi.position = head_p + fc * 0.21 + Vector3(0, 0.34 - float(li) * 0.34, 0)
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					add_child(mi)
				# Thin collider for corner pole
				MeshUtils.add_collider_box(self, p + Vector3(0, 2.8, 0), Vector3(0.32, 5.6, 0.32))

			# Corner street-name green sign blade on NW corner
			var sp := Vector3(rx - 7.9, sy + 3.4, rz + 7.9)
			MeshUtils.add_box(st_sign_green, sp, Vector3(1.5, 0.28, 0.08))


func _make_lens_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col * 0.4
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.08
	m.roughness = 0.2
	return m


func _build_street_lamps_and_furniture(pool_mat: Material, shadow_mat: Material) -> void:
	var sy := CityLayout.SIDEWALK_Y
	var pool_quad := QuadMesh.new()
	pool_quad.size = Vector2(18.0, 18.0)
	pool_quad.orientation = PlaneMesh.FACE_Y

	# Every road segment between consecutive intersections (~68m long)
	for r in CityLayout.ROAD_CENTERS:
		for si in 3:
			var a := CityLayout.ROAD_CENTERS[si] + CityLayout.SIDEWALK_HALF + 5.0
			var b := CityLayout.ROAD_CENTERS[si + 1] - CityLayout.SIDEWALK_HALF - 5.0
			# 3 lamps per side on alternating positions along EW and NS roads
			for li in 3:
				var t := float(li) / 2.0
				var pos_along := lerpf(a, b, t)
				# EW road (z=r): north side (-7.9) and south side (+7.9)
				if li != 1:
					_add_lamp(Vector3(pos_along, sy, r - 7.9), Vector3(0, 0, 1), pool_quad, pool_mat)
					_add_lamp(Vector3(pos_along, sy, r + 7.9), Vector3(0, 0, -1), pool_quad, pool_mat)
				else:
					_add_lamp(Vector3(pos_along, sy, r - 7.9), Vector3(0, 0, 1), pool_quad, pool_mat)
					# Street furniture mid-block: bench, trash bin, palm/tree!
					_add_trash_bin(Vector3(pos_along + 3.2, sy, r + 8.1))
					_add_street_bench(Vector3(pos_along - 2.6, sy, r + 9.2), PI)
					_add_hydrant(Vector3(a + 2.0, sy, r + 7.8))
					_add_speed_sign(Vector3(a + 4.5, sy, r + 8.0), PI * 0.5)

				# Street trees (mix of coastal palms along major boulevards & lush broadleaf!)
				if absf(r) == 45.0:
					if li == 0 or li == 2:
						var side_z := -8.8 if (li == 0) else 8.8
						_add_palm(Vector3(pos_along + 5.8, sy, r + side_z), shadow_mat)
						_add_palm(Vector3(pos_along - 5.8, sy, r - side_z), shadow_mat)
				else:
					if li == 1:
						_add_broadleaf_tree(Vector3(pos_along + 8.0, sy, r - 8.6), shadow_mat, 1.0)
						_add_palm(Vector3(pos_along - 8.0, sy, r + 8.6), shadow_mat)

				# NS road (x=r): west side (-7.9) and east side (+7.9)
				if li == 0 or li == 2:
					_add_lamp(Vector3(r - 7.9, sy, pos_along), Vector3(1, 0, 0), pool_quad, pool_mat)
					_add_lamp(Vector3(r + 7.9, sy, pos_along), Vector3(-1, 0, 0), pool_quad, pool_mat)
				else:
					_add_trash_bin(Vector3(r - 8.1, sy, pos_along + 2.5))
					_add_street_bench(Vector3(r + 9.1, sy, pos_along - 2.0), -PI * 0.5)
					_add_hydrant(Vector3(r - 7.8, sy, b - 2.0))
					if absf(r) == 45.0:
						_add_palm(Vector3(r - 8.8, sy, pos_along - 6.0), shadow_mat)
						_add_palm(Vector3(r + 8.8, sy, pos_along + 6.0), shadow_mat)
					else:
						_add_broadleaf_tree(Vector3(r + 8.8, sy, pos_along + 6.5), shadow_mat, 0.92)


func _add_lamp(pos: Vector3, arm_dir: Vector3, pool_quad: QuadMesh, pool_mat: Material) -> void:
	MeshUtils.add_cylinder(st_pole, pos, 0.14, 0.08, 6.2, 8)
	var top := pos + Vector3(0, 6.1, 0)
	var tip := top + arm_dir * 1.9 + Vector3(0, 0.25, 0)
	var arm_size := Vector3(1.9, 0.10, 0.10) if absf(arm_dir.x) > 0.5 else Vector3(0.10, 0.10, 1.9)
	MeshUtils.add_box(st_pole, (top + tip) * 0.5, arm_size)
	MeshUtils.add_box(st_pole_dark, tip, Vector3(0.62, 0.18, 0.40) if absf(arm_dir.x) > 0.5 else Vector3(0.40, 0.18, 0.62))
	MeshUtils.add_box(st_lamp_bulb, tip + Vector3(0, -0.14, 0), Vector3(0.54, 0.14, 0.34) if absf(arm_dir.x) > 0.5 else Vector3(0.34, 0.14, 0.54))

	# Register OmniLight3D target slightly below bulb
	day_night.lamp_positions.append(tip + Vector3(0, -0.8, 0))

	# Soft additive fake ground light pool visible on road below every lamp at night (0 GPU light cost!)
	var pool := MeshInstance3D.new()
	pool.mesh = pool_quad
	pool.material_override = pool_mat
	pool.position = Vector3(tip.x, 0.035, tip.z)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool)

	# Keep pole collider subtle so sidewalk driving stays fun
	MeshUtils.add_collider_box(self, pos + Vector3(0, 2.2, 0), Vector3(0.26, 4.4, 0.26))


func _add_street_bench(pos: Vector3, rot_y: float) -> void:
	if _sc_bench:
		var inst := _sc_bench.instantiate() as Node3D
		inst.position = pos
		inst.rotation.y = rot_y
		inst.scale = Vector3(1.45, 1.45, 1.45)
		add_child(inst)
		return
	var xf := Transform3D(Basis(Vector3.UP, rot_y), pos)
	MeshUtils.add_box_xform(st_bench_wood, xf * Transform3D(Basis(), Vector3(0, 0.46, 0)), Vector3(1.9, 0.08, 0.52))
	MeshUtils.add_box_xform(st_bench_wood, xf * Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0, 0.80, -0.21)), Vector3(1.9, 0.42, 0.07))
	MeshUtils.add_box_xform(st_pole_dark, xf * Transform3D(Basis(), Vector3(-0.76, 0.23, 0)), Vector3(0.10, 0.46, 0.46))
	MeshUtils.add_box_xform(st_pole_dark, xf * Transform3D(Basis(), Vector3(0.76, 0.23, 0)), Vector3(0.10, 0.46, 0.46))


func _add_trash_bin(pos: Vector3) -> void:
	if _sc_trash:
		var inst := _sc_trash.instantiate() as Node3D
		# Hide the duplicate rusted variant inside the GLTF and center the clean galvanized bin at x=0
		for ch in inst.get_children():
			if "rust" in str(ch.name):
				ch.visible = false
		var wrap := Node3D.new()
		wrap.position = pos
		inst.position = Vector3(-0.5, 0, 0)
		wrap.add_child(inst)
		wrap.scale = Vector3(1.05, 1.05, 1.05)
		add_child(wrap)
		return
	MeshUtils.add_cylinder(st_trash, pos, 0.28, 0.30, 0.86, 8)
	MeshUtils.add_cylinder(st_pole_dark, pos + Vector3(0, 0.86, 0), 0.31, 0.28, 0.14, 8)


func _add_hydrant(pos: Vector3) -> void:
	if _sc_hydrant:
		var inst := _sc_hydrant.instantiate() as Node3D
		for ch in inst.get_children():
			if "aged" in str(ch.name):
				ch.visible = false
		var wrap := Node3D.new()
		wrap.position = pos
		inst.position = Vector3(0.3, 0, 0)
		wrap.add_child(inst)
		wrap.scale = Vector3(1.08, 1.08, 1.08)
		add_child(wrap)
		return
	MeshUtils.add_cylinder(st_hydrant, pos, 0.18, 0.15, 0.68, 8)
	MeshUtils.add_cylinder(st_hydrant, pos + Vector3(0, 0.68, 0), 0.18, 0.09, 0.18, 8)
	MeshUtils.add_box(st_hydrant, pos + Vector3(0, 0.46, 0), Vector3(0.46, 0.12, 0.12))


func _build_park_photogrammetry_props() -> void:
	var sy := CityLayout.SIDEWALK_Y
	# Real Poly Haven ornate lamps & concrete planter boxes flanking Central Park plaza!
	if _sc_lamp_park:
		for lp: Vector3 in [
			Vector3(-6.0, sy, 13.5), Vector3(6.0, sy, 13.5),
			Vector3(-6.0, sy, -13.5), Vector3(6.0, sy, -13.5),
			Vector3(-13.5, sy, -6.0), Vector3(13.5, sy, 6.0),
		]:
			var l := _sc_lamp_park.instantiate() as Node3D
			l.position = lp
			l.scale = Vector3(1.18, 1.18, 1.18)
			add_child(l)
			day_night.lamp_positions.append(lp + Vector3(0, 4.1, 0))
	if _sc_planter:
		for pp: Vector3 in [
			Vector3(-6.0, sy, 31.5), Vector3(6.0, sy, 31.5),
			Vector3(-6.0, sy, -31.5), Vector3(6.0, sy, -31.5),
			Vector3(-22.0, sy, 35.8), Vector3(22.0, sy, 35.8),
		]:
			var pb := _sc_planter.instantiate() as Node3D
			pb.position = pp
			pb.scale = Vector3(1.5, 1.5, 1.5)
			add_child(pb)


func _build_road_barriers() -> void:
	if not _sc_barrier:
		return
	# Place chipped photogrammetry jersey barriers along the outer road dead-ends
	for r: float in CityLayout.ROAD_CENTERS:
		for end_sign: float in [-1.0, 1.0]:
			for off: float in [-3.4, 0.0, 3.4]:
				var b1 := _sc_barrier.instantiate() as Node3D
				b1.position = Vector3(r + off, 0.0, end_sign * 141.8)
				b1.scale = Vector3(1.35, 1.25, 1.25)
				add_child(b1)
				var b2 := _sc_barrier.instantiate() as Node3D
				b2.position = Vector3(end_sign * 141.8, 0.0, r + off)
				b2.rotation.y = PI * 0.5
				b2.scale = Vector3(1.35, 1.25, 1.25)
				add_child(b2)


func _add_speed_sign(pos: Vector3, rot_y: float) -> void:
	MeshUtils.add_cylinder(st_pole, pos, 0.045, 0.045, 2.5, 6)
	var xf := Transform3D(Basis(Vector3.UP, rot_y), pos + Vector3(0, 2.25, 0))
	MeshUtils.add_box_xform(st_sign_white, xf, Vector3(0.58, 0.72, 0.05))
	MeshUtils.add_box_xform(st_sign_red, xf * Transform3D(Basis(), Vector3(0, 0.28, 0.03)), Vector3(0.50, 0.08, 0.02))


func _build_bus_stops(shadow_mat: Material) -> void:
	var sy := CityLayout.SIDEWALK_Y
	var stops := [
		{"pos": Vector3(-16.0, sy, 35.8), "rot": 0.0},      # Facing Central Park south avenue
		{"pos": Vector3(18.0, sy, -35.8), "rot": PI},       # Facing north avenue
		{"pos": Vector3(-35.8, sy, -18.0), "rot": -PI * 0.5},
		{"pos": Vector3(35.8, sy, 18.0), "rot": PI * 0.5},
	]
	for st_cfg in stops:
		var p: Vector3 = st_cfg["pos"]
		var rot: float = st_cfg["rot"]
		if _sc_bus_stop:
			var inst := _sc_bus_stop.instantiate() as Node3D
			var s := 2.75 / 1.77
			inst.scale = Vector3(s, s, s)
			inst.position = p + Vector3(0, 0.88 * s, 0)
			inst.rotation.y = rot
			add_child(inst)
			if _sc_newsbox:
				var nb := _sc_newsbox.instantiate() as Node3D
				var ns := 1.18 / 1.91
				nb.scale = Vector3(ns, ns, ns)
				nb.position = p + Basis(Vector3.UP, rot) * Vector3(3.1, 0.96 * ns, 0.35)
				nb.rotation.y = rot
				add_child(nb)
			continue
		var xf := Transform3D(Basis(Vector3.UP, rot), p)
		# Roof canopy + steel posts
		MeshUtils.add_box_xform(st_pole_dark, xf * Transform3D(Basis(), Vector3(0, 2.48, 0)), Vector3(4.2, 0.12, 1.8))
		MeshUtils.add_box_xform(st_pole_dark, xf * Transform3D(Basis(), Vector3(-1.95, 1.24, -0.75)), Vector3(0.10, 2.48, 0.10))
		MeshUtils.add_box_xform(st_pole_dark, xf * Transform3D(Basis(), Vector3(1.95, 1.24, -0.75)), Vector3(0.10, 2.48, 0.10))
		MeshUtils.add_box_xform(st_pole_dark, xf * Transform3D(Basis(), Vector3(-1.95, 1.24, 0.75)), Vector3(0.10, 2.48, 0.10))
		MeshUtils.add_box_xform(st_pole_dark, xf * Transform3D(Basis(), Vector3(1.95, 1.24, 0.75)), Vector3(0.10, 2.48, 0.10))
		# Glass windbreak back panel & shelter bench
		MeshUtils.add_box_xform(st_bus_glass, xf * Transform3D(Basis(), Vector3(0, 1.22, -0.76)), Vector3(3.8, 2.0, 0.06))
		MeshUtils.add_box_xform(st_bench_wood, xf * Transform3D(Basis(), Vector3(0, 0.46, -0.35)), Vector3(2.8, 0.08, 0.46))
		# Bus stop pole + blue/white sign
		MeshUtils.add_cylinder(st_pole, xf * Vector3(2.5, 0, 0.5), 0.05, 0.05, 2.8, 6)
		MeshUtils.add_box_xform(st_sign_green, xf * Transform3D(Basis(), Vector3(2.5, 2.55, 0.5)), Vector3(0.48, 0.62, 0.06))
		MeshUtils.add_contact_shadow(self, p, 4.6, 2.2, shadow_mat)


func _build_park_trees(shadow_mat: Material) -> void:
	var sy := CityLayout.SIDEWALK_Y
	# Lush grove inside Central Park (avoiding fountain plaza radius 13m & walkways ±4m!)
	var tree_spots := [
		Vector2(-19, -19), Vector2(-26, -12), Vector2(-13, -26),
		Vector2(-19, 19), Vector2(-26, 13), Vector2(-12, 26),
		Vector2(19, 19), Vector2(26, 12), Vector2(13, 26),
		Vector2(26, -24), Vector2(11, -27), Vector2(27, -10),
	]
	for tp in tree_spots:
		var p := Vector3(tp.x, sy, tp.y)
		if rng.randf() < 0.35:
			_add_palm(p, shadow_mat)
		else:
			_add_broadleaf_tree(p, shadow_mat, rng.randf_range(0.95, 1.38))


func _add_palm(base: Vector3, shadow_mat: Material) -> void:
	if _sc_palm:
		var inst := _sc_palm.instantiate() as Node3D
		var target_h := rng.randf_range(10.0, 13.0)
		var s := target_h / 1.90
		inst.scale = Vector3(s, s, s)
		inst.position = base + Vector3(0, 0.96 * s - 0.12, 0)
		inst.rotation.y = rng.randf() * TAU
		add_child(inst)
		MeshUtils.add_collider_box(self, base + Vector3(0, 2.5, 0), Vector3(0.55, 5.0, 0.55))
		return
	# Seamless curved ringed palm trunk (zero stepped gaps!)
	var h := rng.randf_range(8.5, 12.2)
	var lean_dir := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
	var lean_mag := rng.randf_range(0.65, 1.5)
	var segs := 8
	var prev_pos := base
	var prev_r := 0.34
	for i in range(1, segs + 1):
		var t := float(i) / float(segs)
		var next_pos := base + Vector3(0, h * t, 0) + lean_dir * (lean_mag * t * t)
		var next_r := lerpf(0.34, 0.14, t)
		MeshUtils.add_tube_segment(st_trunk_palm, prev_pos, next_pos, prev_r, next_r, 8, Color(0.72, 0.72, 0.72), Color.WHITE, float(i - 1) * 0.5, float(i) * 0.5)
		prev_pos = next_pos
		prev_r = next_r

	# 11 Arched alpha-masked palm fronds radiating in 2 tiers
	var crown := prev_pos + Vector3(0, 0.12, 0)
	for fi in 11:
		var ang := float(fi) * TAU / 11.0 + rng.randf_range(-0.15, 0.15)
		var tier_pitch := 0.25 if fi % 2 == 0 else -0.20
		var flen := rng.randf_range(3.2, 4.3)
		var fwid := rng.randf_range(1.15, 1.45)
		_add_palm_frond(st_palm_fronds, crown, ang, tier_pitch, flen, fwid)

	MeshUtils.add_contact_shadow(self, base, 3.8, 3.8, shadow_mat)
	MeshUtils.add_collider_box(self, base + Vector3(0, 2.5, 0), Vector3(0.55, 5.0, 0.55))


func _add_palm_frond(st: SurfaceTool, origin: Vector3, yaw: float, pitch: float, length: float, width: float) -> void:
	# 4-segment arched ribbon card with alpha-masked palm leaflets
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw)) * (width * 0.5)
	var steps := 4
	var pts_l: Array[Vector3] = []
	var pts_r: Array[Vector3] = []
	var uvs_v: Array[float] = []
	for i in steps + 1:
		var t := float(i) / float(steps)
		var y_arch := sin(t * PI * 0.85) * 0.85 + pitch * t * 1.4 - t * t * 1.75
		var center := origin + fwd * (t * length) + Vector3(0, y_arch, 0)
		pts_l.append(center - right)
		pts_r.append(center + right)
		uvs_v.append(t)

	for i in steps:
		var p0 := pts_l[i]
		var p1 := pts_r[i]
		var p2 := pts_r[i + 1]
		var p3 := pts_l[i + 1]
		var n := (p1 - p0).cross(p3 - p0).normalized()
		if n.y < 0.0:
			n = -n
		var v0 := uvs_v[i]
		var v1 := uvs_v[i + 1]
		var ao0 := Color(lerpf(0.6, 1.0, v0), v0, 0, 1)
		var ao1 := Color(lerpf(0.6, 1.0, v1), v1, 0, 1)
		st.set_color(ao0); st.set_normal(n); st.set_uv(Vector2(0, v0)); st.add_vertex(p0)
		st.set_color(ao1); st.set_normal(n); st.set_uv(Vector2(1, v1)); st.add_vertex(p2)
		st.set_color(ao0); st.set_normal(n); st.set_uv(Vector2(1, v0)); st.add_vertex(p1)

		st.set_color(ao0); st.set_normal(n); st.set_uv(Vector2(0, v0)); st.add_vertex(p0)
		st.set_color(ao1); st.set_normal(n); st.set_uv(Vector2(0, v1)); st.add_vertex(p3)
		st.set_color(ao1); st.set_normal(n); st.set_uv(Vector2(1, v1)); st.add_vertex(p2)


func _add_broadleaf_tree(base: Vector3, shadow_mat: Material, scale_f: float) -> void:
	if _sc_oak:
		var inst := _sc_oak.instantiate() as Node3D
		var target_h := rng.randf_range(8.5, 11.4) * scale_f
		var s := target_h / 1.84
		inst.scale = Vector3(s, s, s)
		inst.position = base + Vector3(0, 0.94 * s - 0.15, 0)
		inst.rotation.y = rng.randf() * TAU
		add_child(inst)
		MeshUtils.add_collider_box(self, base + Vector3(0, 1.8, 0), Vector3(0.55, 3.6, 0.55))
		return
	# Concrete curb planter ring + tapered branching trunk + 28 layered alpha-cutout botanical leaf spray cards!
	MeshUtils.add_box(st_planter, base + Vector3(0, 0.14, 0), Vector3(1.85, 0.28, 1.85))
	var th := 3.5 * scale_f
	MeshUtils.add_tube_segment(st_trunk_tree, base + Vector3(0, 0.24, 0), base + Vector3(0, 0.24 + th, 0), 0.30 * scale_f, 0.16 * scale_f, 8)

	var fork := base + Vector3(0, th * 0.78, 0)
	var branch_tips: Array[Vector3] = []
	for bi in 4:
		var ba := float(bi) * TAU / 4.0 + rng.randf_range(-0.35, 0.35)
		var b_tip := fork + Vector3(cos(ba) * 1.45, 1.9 + rng.randf_range(-0.2, 0.4), sin(ba) * 1.45) * scale_f
		MeshUtils.add_tube_segment(st_trunk_tree, fork, b_tip, 0.13 * scale_f, 0.06 * scale_f, 6)
		branch_tips.append(b_tip)
	branch_tips.append(base + Vector3(0, th + 1.85 * scale_f, 0))

	# Crossed botanical leaf spray cards around every branch tip (zero clay spheres!)
	for tip_p in branch_tips:
		for ci in 6:
			var yaw := float(ci) * TAU / 6.0 + rng.randf_range(-0.4, 0.4)
			var pitch := rng.randf_range(-0.55, 0.55)
			var card_off := Vector3(rng.randf_range(-0.75, 0.75), rng.randf_range(-0.35, 0.85), rng.randf_range(-0.75, 0.75)) * scale_f
			var card_c := tip_p + card_off
			var card_sz := rng.randf_range(2.2, 3.1) * scale_f
			var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch), card_c)
			var hs := card_sz * 0.5
			var p0 := xf * Vector3(-hs, -hs, 0)
			var p1 := xf * Vector3(hs, -hs, 0)
			var p2 := xf * Vector3(hs, hs, 0)
			var p3 := xf * Vector3(-hs, hs, 0)
			var n := (xf.basis * Vector3.BACK).normalized()
			var ao_low := Color(0.58, 0.25, 0, 1)
			var ao_hi := Color(1.0, 0.92, 0, 1)
			st_tree_leaves.set_color(ao_low); st_tree_leaves.set_normal(n); st_tree_leaves.set_uv(Vector2(0, 1)); st_tree_leaves.add_vertex(p0)
			st_tree_leaves.set_color(ao_hi); st_tree_leaves.set_normal(n); st_tree_leaves.set_uv(Vector2(1, 0)); st_tree_leaves.add_vertex(p2)
			st_tree_leaves.set_color(ao_low); st_tree_leaves.set_normal(n); st_tree_leaves.set_uv(Vector2(1, 1)); st_tree_leaves.add_vertex(p1)
			st_tree_leaves.set_color(ao_low); st_tree_leaves.set_normal(n); st_tree_leaves.set_uv(Vector2(0, 1)); st_tree_leaves.add_vertex(p0)
			st_tree_leaves.set_color(ao_hi); st_tree_leaves.set_normal(n); st_tree_leaves.set_uv(Vector2(0, 0)); st_tree_leaves.add_vertex(p3)
			st_tree_leaves.set_color(ao_hi); st_tree_leaves.set_normal(n); st_tree_leaves.set_uv(Vector2(1, 0)); st_tree_leaves.add_vertex(p2)

	MeshUtils.add_contact_shadow(self, base, 4.6 * scale_f, 4.6 * scale_f, shadow_mat)
	MeshUtils.add_collider_box(self, base + Vector3(0, 1.8, 0), Vector3(0.55, 3.6, 0.55))


func _compute_parked_car_spawns() -> void:
	# Curb-parked cars inside parking strip (±5.65m from road center) + inside Parking Lot!
	var types := ["sedan", "coupe", "suv", "hatchback", "pickup", "taxi"]
	var paints := [
		Color(0.82, 0.20, 0.18), Color(0.18, 0.44, 0.72), Color(0.88, 0.88, 0.86),
		Color(0.18, 0.20, 0.24), Color(0.24, 0.52, 0.42), Color(0.84, 0.66, 0.18),
		Color(0.58, 0.24, 0.34), Color(0.68, 0.70, 0.72),
	]
	# Avoid spawning over starter car at (-4, 39.4)
	var starter := CityLayout.get_starter_car_transform().origin

	# Curb slots along main avenues
	var curb_slots := [
		[Vector3(-72, 0.0, 45 - CityLayout.PARK_OFFSET), PI * 0.5],
		[Vector3(-106, 0.0, 45 + CityLayout.PARK_OFFSET), -PI * 0.5],
		[Vector3(18, 0.0, 45 - CityLayout.PARK_OFFSET), PI * 0.5],
		[Vector3(78, 0.0, 45 + CityLayout.PARK_OFFSET), -PI * 0.5],
		[Vector3(-82, 0.0, -45 + CityLayout.PARK_OFFSET), -PI * 0.5],
		[Vector3(-12, 0.0, -45 - CityLayout.PARK_OFFSET), PI * 0.5],
		[Vector3(86, 0.0, -45 - CityLayout.PARK_OFFSET), PI * 0.5],
		[Vector3(45 + CityLayout.PARK_OFFSET, 0.0, -10), PI],
		[Vector3(45 - CityLayout.PARK_OFFSET, 0.0, -82), 0.0],
		[Vector3(-45 + CityLayout.PARK_OFFSET, 0.0, 14), PI],
		[Vector3(-45 - CityLayout.PARK_OFFSET, 0.0, 88), 0.0],
		# Inside Open Parking Lot (-90, 0)
		[Vector3(-111.2, CityLayout.SIDEWALK_Y, -22), 0.0],
		[Vector3(-103.6, CityLayout.SIDEWALK_Y, -22), 0.0],
		[Vector3(-92.2, CityLayout.SIDEWALK_Y, -22), 0.0],
		[Vector3(-107.4, CityLayout.SIDEWALK_Y, -4), 0.0],
		[Vector3(-96.0, CityLayout.SIDEWALK_Y, -4), 0.0],
		[Vector3(-84.6, CityLayout.SIDEWALK_Y, -4), 0.0],
		[Vector3(-103.6, CityLayout.SIDEWALK_Y, 14), PI],
		[Vector3(-88.4, CityLayout.SIDEWALK_Y, 14), PI],
		# Gas station parked near convenience store
		[Vector3(8.0, 0.04, 86.0), 0.0],
	]
	for i in curb_slots.size():
		var pos: Vector3 = curb_slots[i][0]
		if pos.distance_to(starter) < 9.0:
			continue
		var yaw: float = curb_slots[i][1]
		var ctype: String = types[i % types.size()]
		var col: Color = Color(0.95, 0.74, 0.12) if ctype == "taxi" else paints[(i * 3) % paints.size()]
		parked_car_spawns.append({
			"pos": pos + Vector3(0, 0.42, 0),
			"yaw": yaw,
			"type": ctype,
			"color": col,
		})
		GameManager.parked_positions.append(pos)
