class_name BuildingBuilder
extends Node3D

## Builds detailed multi-part urban buildings across city blocks, alleys, and perimeter skyline.
## Every building includes: stone plinth, recessed storefront windows, doors, awnings, illuminated
## original signs, window-grid PBR upper facade, cornices, projecting balconies, AC units,
## alley dumpsters/pipes, and richly detailed rooftops (parapet, water tank, penthouse, HVAC, antennas).

var assets: AssetLibrary
var day_night: DayNightController
var rng := RandomNumberGenerator.new()

const WALL_FOLDERS := ["painted_plaster_wall", "brick_wall_001", "grey_plaster_02", "brick_wall_04"]
const WALL_PALETTE := [
	Color(0.76, 0.72, 0.66), # Weathered limestone
	Color(0.72, 0.60, 0.54), # Muted terracotta stucco
	Color(0.64, 0.67, 0.68), # Cool urban concrete
	Color(0.70, 0.66, 0.59), # Warm sand concrete
	Color(0.56, 0.59, 0.63), # Slate architectural grey
	Color(0.74, 0.73, 0.70), # Off-white aged plaster
	Color(0.66, 0.52, 0.46), # Dusty brick red
	Color(0.58, 0.61, 0.58), # Desaturated sage stone
]
const AWNING_COLORS := [
	Color(0.46, 0.17, 0.16),
	Color(0.14, 0.28, 0.32),
	Color(0.16, 0.24, 0.38),
	Color(0.48, 0.33, 0.14),
	Color(0.18, 0.32, 0.22),
	Color(0.32, 0.16, 0.24),
]
const SHOP_NAMES := [
	"SOLMAR CAFE", "BAYSIDE TECH", "COASTAL MART", "PALM HOTEL",
	"SUNLINE AUTO", "OCEAN BAKERY", "HARBOR GYM", "MIRA BOOKS",
	"VERDE PHARM", "TIDE RECORDS", "LUNA BARBER", "CORAL MARKET",
	"DRIFT STUDIO", "AMBER BISTRO", "WAVE SURF", "MARINA DELI",
	"AZUL LOUNGE", "CREST OPTIC", "VISTA REALTY", "NOVA FITNESS",
]
const SIGN_COLORS := [
	Color(1.0, 0.74, 0.34),
	Color(0.42, 0.90, 0.96),
	Color(1.0, 0.46, 0.56),
	Color(0.58, 0.96, 0.66),
	Color(0.98, 0.94, 0.82),
]

var _shop_idx: int = 0
var st_trim: SurfaceTool
var st_plinth: SurfaceTool
var st_roof: SurfaceTool
var st_metal: SurfaceTool
var st_ac: SurfaceTool
var st_glass_dark: SurfaceTool
var st_glass_warm: SurfaceTool
var st_door: SurfaceTool
var st_wood_tank: SurfaceTool
var st_alley_dumpster: SurfaceTool
var st_shutter: SurfaceTool
var st_awning_buckets: Array[SurfaceTool] = []
var st_sign_box: SurfaceTool

var _sc_dumpster: PackedScene
var _sc_water_tower: PackedScene
var _hero_bldgs: Array[Dictionary] = []
var _hero_idx: int = 0


func build(p_assets: AssetLibrary, p_day_night: DayNightController) -> void:
	assets = p_assets
	day_night = p_day_night
	rng.seed = 4042026

	_sc_dumpster = load("res://assets/models/cc0/dumpster.glb") as PackedScene
	_sc_water_tower = load("res://assets/models/cc0/water_tower.glb") as PackedScene
	# Only keep skyline towers that look detailed on ALL 4 sides (zero blank windowless walls!)
	_hero_bldgs = [
		{"sc": load("res://assets/models/cc0/bldg_glass_tower.glb"), "sz": Vector3(0.47, 1.89, 0.48), "by": -0.95, "tall": true},
		{"sc": load("res://assets/models/cc0/bldg_art_deco_tower.glb"), "sz": Vector3(0.36, 1.90, 0.32), "by": -0.95, "tall": true},
		{"sc": load("res://assets/models/cc0/bldg_modern_office.glb"), "sz": Vector3(1.60, 1.90, 1.53), "by": -0.95, "tall": false},
	]

	st_trim = MeshUtils.start_st()
	st_plinth = MeshUtils.start_st()
	st_roof = MeshUtils.start_st()
	st_metal = MeshUtils.start_st()
	st_ac = MeshUtils.start_st()
	st_glass_dark = MeshUtils.start_st()
	st_glass_warm = MeshUtils.start_st()
	st_door = MeshUtils.start_st()
	st_wood_tank = MeshUtils.start_st()
	st_alley_dumpster = MeshUtils.start_st()
	st_shutter = MeshUtils.start_st()
	st_sign_box = MeshUtils.start_st()
	for i in AWNING_COLORS.size():
		st_awning_buckets.append(MeshUtils.start_st())

	# Build the 5 urban interior blocks (mixed + boutique) with explorable 6m alleys!
	for bx in 3:
		for bz in 3:
			var btype := CityLayout.block_type(bx, bz)
			if btype == "mixed" or btype == "boutique":
				_build_city_block(CityLayout.BLOCK_CENTERS[bx], CityLayout.BLOCK_CENTERS[bz], btype == "boutique")

	# Build outer perimeter skyline ring (continuous urban edge framing all 4 sides)
	_build_outer_ring()

	# Commit shared batched static detail meshes (super low draw calls for Web/Mobile!)
	var mat_trim := assets.make_pbr_mat("bldg_trim", "concrete_pavement", Color(0.84, 0.81, 0.76), 0.35, 0.85, 0.0, true)
	var mat_plinth := assets.make_pbr_mat("bldg_plinth", "grey_plaster_02", Color(0.52, 0.50, 0.48), 0.4, 0.82, 0.0, true)
	var mat_roof := assets.make_pbr_mat("bldg_roof", "gravel_concrete", Color(0.45, 0.44, 0.43), 0.20, 0.94, 0.0, true)
	var mat_metal := assets.make_simple_mat("bldg_metal", Color(0.24, 0.26, 0.29), 0.45, 0.78)
	var mat_ac := assets.make_simple_mat("bldg_ac", Color(0.76, 0.77, 0.75), 0.55, 0.35)
	var mat_glass_d := assets.make_simple_mat("shop_glass_d", Color(0.04, 0.08, 0.12), 0.05, 0.82)
	var mat_glass_w := assets.make_simple_mat("shop_glass_w", Color(0.14, 0.11, 0.08), 0.08, 0.58, Color(1.0, 0.68, 0.30), 0.24)
	day_night.sign_emit_mats.append(mat_glass_w)
	var mat_door := assets.make_simple_mat("bldg_door", Color(0.22, 0.18, 0.16), 0.5, 0.25)
	var mat_tank := assets.make_pbr_mat("water_tank", "wood_planks", Color(0.66, 0.52, 0.38), 0.55, 0.82, 0.0, false)
	var mat_dumpster := assets.make_pbr_mat("dumpster", "corrugated_iron", Color(0.20, 0.34, 0.24), 0.5, 0.72, 0.45, false)
	var mat_shutter := assets.make_pbr_mat("shutter", "corrugated_iron", Color(0.32, 0.33, 0.35), 0.65, 0.58, 0.62, false)
	var mat_sign_box := assets.make_simple_mat("sign_box", Color(0.11, 0.12, 0.15), 0.55, 0.4)

	add_child(MeshUtils.make_mesh_instance(st_trim, mat_trim, "BuildingTrim", true))
	add_child(MeshUtils.make_mesh_instance(st_plinth, mat_plinth, "BuildingPlinth", true))
	add_child(MeshUtils.make_mesh_instance(st_roof, mat_roof, "BuildingRoofs", false))
	add_child(MeshUtils.make_mesh_instance(st_metal, mat_metal, "BuildingMetal", true))
	add_child(MeshUtils.make_mesh_instance(st_ac, mat_ac, "BuildingACUnits", true))
	add_child(MeshUtils.make_mesh_instance(st_glass_dark, mat_glass_d, "ShopGlassDark", false))
	add_child(MeshUtils.make_mesh_instance(st_glass_warm, mat_glass_w, "ShopGlassWarm", false))
	add_child(MeshUtils.make_mesh_instance(st_door, mat_door, "BuildingDoors", false))
	if not _sc_water_tower:
		add_child(MeshUtils.make_mesh_instance(st_wood_tank, mat_tank, "RoofWaterTanks", true))
	if not _sc_dumpster:
		add_child(MeshUtils.make_mesh_instance(st_alley_dumpster, mat_dumpster, "AlleyDumpsters", true))
	add_child(MeshUtils.make_mesh_instance(st_shutter, mat_shutter, "SecurityShutters", true))
	add_child(MeshUtils.make_mesh_instance(st_sign_box, mat_sign_box, "SignBoxes", false))

	for i in AWNING_COLORS.size():
		var m := assets.make_simple_mat("awning_%d" % i, AWNING_COLORS[i], 0.85, 0.0)
		add_child(MeshUtils.make_mesh_instance(st_awning_buckets[i], m, "Awnings_%d" % i, true))


func _build_city_block(cx: float, cz: float, is_boutique: bool) -> void:
	var y0 := CityLayout.SIDEWALK_Y
	# Subdivide 68x68 m block into 4 quadrants separated by a 6 m explorable alley cross!
	var mat_alley := assets.make_pbr_mat("alley_pad", "asphalt_04", Color(0.62, 0.61, 0.60), 0.25, 0.92)
	var st_ap := MeshUtils.start_st()
	MeshUtils.add_flat_quad(st_ap, Vector3(cx, y0 + 0.006, cz), CityLayout.BLOCK_SIZE - 2.0, CityLayout.ALLEY_WIDTH, Color.WHITE, 0.22)
	if is_boutique:
		# T-alley along Z only going North
		MeshUtils.add_flat_quad(st_ap, Vector3(cx, y0 + 0.006, cz - 17.0), CityLayout.ALLEY_WIDTH, 32.0, Color.WHITE, 0.22)
	else:
		MeshUtils.add_flat_quad(st_ap, Vector3(cx, y0 + 0.006, cz), CityLayout.ALLEY_WIDTH, CityLayout.BLOCK_SIZE - 2.0, Color.WHITE, 0.22)
	add_child(MeshUtils.make_mesh_instance(st_ap, mat_alley, "AlleyPad", false))

	# Place 4 buildings per block (or 3 larger + 2 boutiques) leaving 1.5m sidewalk inset and 6m alley!
	var half_b := CityLayout.BLOCK_HALF - 1.2  # 32.8
	var ah := CityLayout.ALLEY_HALF + 0.4      # 3.4

	if is_boutique:
		var specs := [
			# North-west & north-east facing avenue & T-alley
			{"x0": -half_b, "x1": -ah, "z0": -half_b, "z1": -ah, "h": rng.randf_range(12.5, 19.0), "bal": true},
			{"x0": ah, "x1": half_b, "z0": -half_b, "z1": -ah, "h": rng.randf_range(15.0, 22.0), "bal": true},
			# South long boutique terrace split into 2 distinct shops
			{"x0": -half_b, "x1": 0.0, "z0": ah, "z1": half_b, "h": rng.randf_range(8.5, 13.0), "bal": false},
			{"x0": 0.5, "x1": half_b, "z0": ah, "z1": half_b, "h": rng.randf_range(11.0, 16.5), "bal": true},
		]
		for sp: Dictionary in specs:
			var w: float = sp["x1"] - sp["x0"]
			var d: float = sp["z1"] - sp["z0"]
			var bx: float = cx + (float(sp["x0"]) + float(sp["x1"])) * 0.5
			var bz: float = cz + (float(sp["z0"]) + float(sp["z1"])) * 0.5
			_create_building(Vector3(bx, y0, bz), Vector2(w, d), sp["h"], sp["bal"], true)
	else:
		# Four corner parcels with taller anchor tower on one quadrant
		var tall_idx := rng.randi_range(0, 3)
		var quads := [
			[-half_b, -ah, -half_b, -ah],
			[ah, half_b, -half_b, -ah],
			[-half_b, -ah, ah, half_b],
			[ah, half_b, ah, half_b],
		]
		for i in 4:
			var q: Array = quads[i]
			var w: float = float(q[1]) - float(q[0])
			var d: float = float(q[3]) - float(q[2])
			var bx: float = cx + (float(q[0]) + float(q[1])) * 0.5
			var bz: float = cz + (float(q[2]) + float(q[3])) * 0.5
			var h := rng.randf_range(24.0, 32.0) if i == tall_idx else rng.randf_range(11.5, 21.0)
			var is_corner_bal := rng.randf() > 0.28
			_create_building(Vector3(bx, y0, bz), Vector2(w, d), h, is_corner_bal, true)

	# Alley props: dumpsters & crates along alley walls (kept clear of center driving line!)
	_place_dumpster(Vector3(cx - half_b + 8.0, y0, cz - ah + 0.9), 0.0)
	_place_dumpster(Vector3(cx + half_b - 9.0, y0, cz + ah - 0.9), PI)
	if not is_boutique:
		_place_dumpster(Vector3(cx - ah + 0.9, y0, cz - 14.0), PI * 0.5)
		_place_dumpster(Vector3(cx + ah - 0.9, y0, cz + 14.0), -PI * 0.5)


func _build_outer_ring() -> void:
	var y0 := CityLayout.SIDEWALK_Y
	# North & South rows (z = ±170), skipping directly aligned visual corridors feels cozy & urban!
	for side_z: float in [-170.0, 170.0]:
		var x := -184.0
		while x < 180.0:
			var w := rng.randf_range(24.0, 34.0)
			if x + w > 188.0:
				w = 188.0 - x
			var d := rng.randf_range(26.0, 34.0)
			var h := rng.randf_range(16.0, 38.0)
			var bcx: float = x + w * 0.5
			var bcz: float = side_z + (2.5 if side_z > 0.0 else -2.5)
			_create_building(Vector3(bcx, y0, bcz), Vector2(w - 2.0, d), h, h < 26.0, false)
			x += w + 2.5

	# West & East rows (x = ±170) between z = -140 and +140
	for side_x: float in [-170.0, 170.0]:
		var z := -140.0
		while z < 134.0:
			var d := rng.randf_range(24.0, 34.0)
			if z + d > 142.0:
				d = 142.0 - z
			var w := rng.randf_range(26.0, 34.0)
			var h := rng.randf_range(14.0, 36.0)
			var bcx: float = side_x + (2.5 if side_x > 0.0 else -2.5)
			var bcz: float = z + d * 0.5
			_create_building(Vector3(bcx, y0, bcz), Vector2(w, d - 2.0), h, h < 25.0, false)
			z += d + 2.5


func _create_building(base_center: Vector3, footprint: Vector2, height: float, with_balconies: bool, detailed_street: bool) -> void:
	var w := footprint.x
	var d := footprint.y
	var cx := base_center.x
	var cz := base_center.z
	var y0 := base_center.y

	# 1. Place sculpted CC0 glass/art-deco skyline towers sparingly on outer skyline & anchor corners
	#    while keeping detailed all-4-sides PBR parallax-window buildings on street blocks!
	if not _hero_bldgs.is_empty() and not detailed_street and rng.randf() < 0.28:
		var pick: Dictionary = _hero_bldgs[_hero_idx % _hero_bldgs.size()]
		_hero_idx += 1
		if _place_cc0_building(pick, base_center, footprint):
			return
	_hero_idx += 1

	# 2. Pick cohesive realistic PBR facade material
	var folder: String = WALL_FOLDERS[rng.randi() % WALL_FOLDERS.size()]
	var tint: Color = WALL_PALETTE[rng.randi() % WALL_PALETTE.size()]
	var trim: Color = Color(0.68, 0.65, 0.61) if folder != "brick_wall_04" else Color(0.46, 0.43, 0.40)
	var is_brick := folder.begins_with("brick")
	var grid := Vector2(0.28, 0.27) if height > 18.0 else Vector2(0.32, 0.29)
	var wsize := Vector2(0.60, 0.64) if folder == "grey_plaster_02" else Vector2(0.52, 0.58)
	var lit_p := rng.randf_range(0.28, 0.46)
	var fmat := assets.make_facade_mat(folder, tint, trim, grid, wsize, lit_p, rng.randf() * 100.0, 0.16 if is_brick else 0.18)

	# 2. Upper facade body (starts at y=4.0m so ground floor is clean storefront!)
	var gf_h := 4.1
	var upper_h := maxf(4.0, height - gf_h)
	var st_body := MeshUtils.start_st()
	# Build from y=0 locally so window_facade shader ground-AO works accurately
	MeshUtils.add_box(st_body, Vector3(0, gf_h + upper_h * 0.5, 0), Vector3(w, upper_h, d), Color(0.75, 0.75, 0.75), Color.WHITE, 0.25)
	# Optional upper setback tower for skyscrapers > 22m
	var has_setback := height > 22.0 and w > 18.0 and d > 18.0
	var top_y := height
	if has_setback:
		var sh := rng.randf_range(5.5, 9.0)
		MeshUtils.add_box(st_body, Vector3(0, height + sh * 0.5, 0), Vector3(w * 0.68, sh, d * 0.68), Color(0.85, 0.85, 0.85), Color.WHITE, 0.25)
		top_y = height + sh
	var body_mi := MeshUtils.make_mesh_instance(st_body, fmat, "Bldg", true)
	body_mi.position = Vector3(cx, y0, cz)
	add_child(body_mi)

	# Solid physics collider for the building footprint
	MeshUtils.add_collider_box(self, Vector3(cx, y0 + height * 0.5, cz), Vector3(w, height, d))

	# 3. Ground floor plinth + recessed storefront bay
	MeshUtils.add_box(st_plinth, Vector3(cx, y0 + gf_h * 0.5, cz), Vector3(w + 0.16, gf_h, d + 0.16), Color(0.7, 0.7, 0.7), Color.WHITE, 0.25)
	# Heavy cornice band separating ground floor from upper stories
	MeshUtils.add_box(st_trim, Vector3(cx, y0 + gf_h + 0.18, cz), Vector3(w + 0.55, 0.36, d + 0.55), Color(0.78, 0.78, 0.78), Color.WHITE, 0.35)
	# Roofline cornice & raised parapet walls
	MeshUtils.add_box(st_trim, Vector3(cx, y0 + height + 0.18, cz), Vector3(w + 0.6, 0.42, d + 0.6), Color(0.85, 0.85, 0.85), Color.WHITE, 0.35)
	# Parapet rim around roof edge
	var pw := 0.42
	var ph := 0.85
	MeshUtils.add_box(st_trim, Vector3(cx, y0 + height + ph * 0.5 + 0.35, cz - d * 0.5 + pw * 0.5), Vector3(w, ph, pw))
	MeshUtils.add_box(st_trim, Vector3(cx, y0 + height + ph * 0.5 + 0.35, cz + d * 0.5 - pw * 0.5), Vector3(w, ph, pw))
	MeshUtils.add_box(st_trim, Vector3(cx - w * 0.5 + pw * 0.5, y0 + height + ph * 0.5 + 0.35, cz), Vector3(pw, ph, d))
	MeshUtils.add_box(st_trim, Vector3(cx + w * 0.5 - pw * 0.5, y0 + height + ph * 0.5 + 0.35, cz), Vector3(pw, ph, d))
	# Gravel roof deck
	MeshUtils.add_flat_quad(st_roof, Vector3(cx, y0 + height + 0.40, cz), w - pw * 2.0, d - pw * 2.0, Color.WHITE, 0.2)

	# 4. Street-level storefront glazing, doors, awnings, and glowing signs
	var awning_idx := rng.randi() % AWNING_COLORS.size()
	if detailed_street:
		_add_storefront_faces(cx, cz, y0, w, d, awning_idx)
	else:
		# Simpler storefront windows on outer perimeter buildings
		_add_simple_storefront(cx, cz, y0, w, d, awning_idx)

	# 5. Projecting 3D balconies with guardrails on residential buildings
	if with_balconies and upper_h > 6.5:
		_add_balconies(cx, cz, y0 + gf_h, w, d, upper_h)

	# 6. Wall-mounted AC units on side facades
	if detailed_street:
		_add_ac_units(cx, cz, y0 + gf_h, w, d, upper_h)

	# 7. Rich rooftop props (visible in top-down screenshot and street silhouettes!)
	var roof_y := y0 + top_y + 0.40
	var roof_rx := (w * 0.68 if has_setback else w) * 0.32
	var roof_rz := (d * 0.68 if has_setback else d) * 0.32
	if has_setback:
		MeshUtils.add_box(st_trim, Vector3(cx, y0 + top_y + 0.16, cz), Vector3(w * 0.68 + 0.4, 0.34, d * 0.68 + 0.4))
		MeshUtils.add_flat_quad(st_roof, Vector3(cx, roof_y, cz), w * 0.68, d * 0.68, Color.WHITE, 0.2)

	# Elevator / stair penthouse
	MeshUtils.add_box(st_trim, Vector3(cx - roof_rx * 0.45, roof_y + 1.4, cz - roof_rz * 0.35), Vector3(4.2, 2.8, 3.8))
	MeshUtils.add_box(st_door, Vector3(cx - roof_rx * 0.45 + 2.12, roof_y + 1.0, cz - roof_rz * 0.35), Vector3(0.08, 2.0, 0.95))

	# HVAC units
	MeshUtils.add_box(st_ac, Vector3(cx + roof_rx * 0.5, roof_y + 0.65, cz + roof_rz * 0.4), Vector3(2.2, 1.3, 1.6))
	MeshUtils.add_box(st_metal, Vector3(cx + roof_rx * 0.5, roof_y + 1.32, cz + roof_rz * 0.4), Vector3(1.5, 0.08, 1.1))
	if w > 18.0:
		MeshUtils.add_box(st_ac, Vector3(cx + roof_rx * 0.2, roof_y + 0.55, cz - roof_rz * 0.55), Vector3(1.8, 1.1, 1.4))

	# Elevated rooftop water tank on ~55% of buildings (real CC0 wooden water tower!)
	if rng.randf() < 0.58:
		var tx := cx + roof_rx * 0.45
		var tz := cz - roof_rz * 0.45
		if _sc_water_tower:
			var wt := _sc_water_tower.instantiate() as Node3D
			var ws := 5.6 / 1.90
			wt.scale = Vector3(ws, ws, ws)
			wt.position = Vector3(tx, roof_y + 0.95 * ws, tz)
			add_child(wt)
		else:
			for lx in [-0.75, 0.75]:
				for lz in [-0.75, 0.75]:
					MeshUtils.add_box(st_metal, Vector3(tx + lx, roof_y + 1.0, tz + lz), Vector3(0.16, 2.0, 0.16))
			MeshUtils.add_cylinder(st_wood_tank, Vector3(tx, roof_y + 2.0, tz), 1.35, 1.32, 2.6, 10)
			MeshUtils.add_cylinder(st_metal, Vector3(tx, roof_y + 4.6, tz), 1.48, 0.08, 0.85, 10)

	# Antenna mast on taller buildings
	if height > 15.0 and rng.randf() < 0.7:
		var ax := cx - roof_rx * 0.3
		var az := cz + roof_rz * 0.55
		var ah := rng.randf_range(4.5, 8.5)
		MeshUtils.add_cylinder(st_metal, Vector3(ax, roof_y, az), 0.11, 0.04, ah, 6)
		MeshUtils.add_box(st_metal, Vector3(ax, roof_y + ah * 0.72, az), Vector3(1.8, 0.07, 0.07))
		MeshUtils.add_box(st_metal, Vector3(ax, roof_y + ah * 0.88, az), Vector3(0.07, 0.07, 1.3))


func _add_storefront_faces(cx: float, cz: float, y0: float, w: float, d: float, awning_idx: int) -> void:
	# Choose which sides face outward toward main streets (add signage + awnings!)
	var sides := [
		{"n": Vector3(0, 0, 1), "len": w, "dist": d * 0.5 + 0.09, "rot": 0.0},
		{"n": Vector3(0, 0, -1), "len": w, "dist": d * 0.5 + 0.09, "rot": PI},
		{"n": Vector3(1, 0, 0), "len": d, "dist": w * 0.5 + 0.09, "rot": PI * 0.5},
		{"n": Vector3(-1, 0, 0), "len": d, "dist": w * 0.5 + 0.09, "rot": -PI * 0.5},
	]
	for si in sides.size():
		var sd: Dictionary = sides[si]
		var n: Vector3 = sd["n"]
		var span: float = sd["len"]
		var dist: float = sd["dist"]
		var rot: float = sd["rot"]
		var tangent := Vector3(n.z, 0, -n.x)
		var base := Vector3(cx, y0, cz) + n * dist
		# Only put full glowing shopfronts on the 2 sides closest to outer avenue
		var bays := maxi(2, int(span / 4.8))
		var bay_w := (span - 2.0) / float(bays)
		for b in bays:
			var offset := - (span - 2.0) * 0.5 + (float(b) + 0.5) * bay_w
			var pos := base + tangent * offset
			var xf := Transform3D(Basis(Vector3.UP, rot), pos + Vector3(0, 1.85, 0))
			# Architectural pilaster column between every storefront bay (depth & SSAO shadows!)
			var pil_pos := base + tangent * (offset - bay_w * 0.5) + n * 0.10 + Vector3(0, 2.05, 0)
			MeshUtils.add_box_xform(st_plinth, Transform3D(Basis(Vector3.UP, rot), pil_pos), Vector3(0.42, 4.1, 0.24))
			if b == bays / 2 and si < 2:
				# Entry door bay with overhead lintel hood
				MeshUtils.add_box_xform(st_door, Transform3D(Basis(Vector3.UP, rot), pos + Vector3(0, 1.15, 0)), Vector3(1.5, 2.3, 0.14))
				MeshUtils.add_box_xform(st_glass_warm, xf * Transform3D(Basis(), Vector3(0, 0.3, 0.06)), Vector3(1.15, 1.4, 0.04))
			else:
				# Display window or rolled steel security shutter (gritty urban variety!)
				if rng.randf() < 0.20:
					MeshUtils.add_box_xform(st_shutter, xf, Vector3(bay_w - 0.85, 2.15, 0.10))
				else:
					var gst := st_glass_warm if rng.randf() < 0.52 else st_glass_dark
					MeshUtils.add_box_xform(gst, xf, Vector3(bay_w - 0.85, 2.15, 0.08))
					MeshUtils.add_box_xform(st_metal, xf * Transform3D(Basis(), Vector3(0, 0, 0.05)), Vector3(0.09, 2.2, 0.08))
					MeshUtils.add_box_xform(st_metal, xf * Transform3D(Basis(), Vector3(0, 0.45, 0.05)), Vector3(bay_w - 0.82, 0.08, 0.08))
		# Vertical corner rain drainpipe running full height of building
		var pipe_p := base + tangent * (span * 0.48) + n * 0.14 + Vector3(0, 6.2, 0)
		MeshUtils.add_box_xform(st_metal, Transform3D(Basis(Vector3.UP, rot), pipe_p), Vector3(0.11, 12.2, 0.11))

		# Angled canvas awning + shop sign on street-facing sides
		if si == rng.randi() % 2 or si == (0 if cz < 0 else 1) or span > 20.0:
			var aw_xf := Transform3D(Basis(Vector3.UP, rot) * Basis(Vector3.RIGHT, 0.34), base + n * 0.82 + Vector3(0, 3.05, 0))
			MeshUtils.add_box_xform(st_awning_buckets[awning_idx], aw_xf, Vector3(span - 3.0, 0.10, 1.75))
			# Hanging illuminated shopfront sign
			if rng.randf() < 0.72:
				var sign_name: String = SHOP_NAMES[_shop_idx % SHOP_NAMES.size()]
				_shop_idx += 1
				var s_pos := base + n * 0.22 + Vector3(0, 3.65, 0)
				MeshUtils.add_box_xform(st_sign_box, Transform3D(Basis(Vector3.UP, rot), s_pos), Vector3(minf(span - 4.0, 7.6), 0.78, 0.22))
				var lbl := Label3D.new()
				lbl.text = sign_name
				lbl.font_size = 52
				lbl.pixel_size = 0.0095
				lbl.modulate = SIGN_COLORS[rng.randi() % SIGN_COLORS.size()]
				lbl.outline_size = 6
				lbl.outline_modulate = Color(0.05, 0.05, 0.08)
				lbl.shaded = false
				lbl.position = s_pos + n * 0.13
				lbl.rotation = Vector3(0, rot, 0)
				add_child(lbl)


func _add_simple_storefront(cx: float, cz: float, y0: float, w: float, d: float, awning_idx: int) -> void:
	# Only decorate the inward side facing the district center
	var to_center := Vector3(-cx, 0, -cz)
	var n := Vector3.ZERO
	var span := 0.0
	var dist := 0.0
	var rot := 0.0
	if absf(to_center.z) > absf(to_center.x):
		n = Vector3(0, 0, signf(to_center.z))
		span = w
		dist = d * 0.5 + 0.09
		rot = 0.0 if n.z > 0 else PI
	else:
		n = Vector3(signf(to_center.x), 0, 0)
		span = d
		dist = w * 0.5 + 0.09
		rot = PI * 0.5 if n.x > 0 else -PI * 0.5
	var base := Vector3(cx, y0, cz) + n * dist
	var gst := st_glass_warm if rng.randf() < 0.55 else st_glass_dark
	MeshUtils.add_box_xform(gst, Transform3D(Basis(Vector3.UP, rot), base + Vector3(0, 1.9, 0)), Vector3(span - 3.6, 2.2, 0.08))
	var aw_xf := Transform3D(Basis(Vector3.UP, rot) * Basis(Vector3.RIGHT, 0.34), base + n * 0.78 + Vector3(0, 3.05, 0))
	MeshUtils.add_box_xform(st_awning_buckets[awning_idx], aw_xf, Vector3(span - 4.0, 0.10, 1.6))


func _add_balconies(cx: float, cz: float, base_y: float, w: float, d: float, upper_h: float) -> void:
	var floors := mini(4, int(upper_h / 3.4))
	# Balconies on +Z and -Z faces
	for sgn: float in [-1.0, 1.0]:
		if rng.randf() < 0.35:
			continue
		var count := maxi(2, int((w - 5.0) / 7.5))
		for fi in range(1, floors + 1):
			var fy := base_y + float(fi) * 3.35 - 0.5
			if fy > base_y + upper_h - 1.2:
				break
			for bi in count:
				var ox := -(w - 7.0) * 0.5 + (float(bi) / maxf(1.0, float(count - 1))) * (w - 7.0) if count > 1 else 0.0
				var bz: float = cz + sgn * (d * 0.5 + 0.65)
				# Concrete slab
				MeshUtils.add_box(st_trim, Vector3(cx + ox, fy, bz), Vector3(3.4, 0.22, 1.28))
				# Railing top bar + end posts + front vertical bars
				MeshUtils.add_box(st_metal, Vector3(cx + ox, fy + 1.02, bz + sgn * 0.58), Vector3(3.4, 0.07, 0.07))
				MeshUtils.add_box(st_metal, Vector3(cx + ox - 1.65, fy + 0.55, bz), Vector3(0.06, 0.06, 1.22))
				MeshUtils.add_box(st_metal, Vector3(cx + ox + 1.65, fy + 0.55, bz), Vector3(0.06, 0.06, 1.22))
				for px in [-1.62, -0.8, 0.0, 0.8, 1.62]:
					MeshUtils.add_box(st_metal, Vector3(cx + ox + px, fy + 0.56, bz + sgn * 0.58), Vector3(0.05, 0.92, 0.05))


func _add_ac_units(cx: float, cz: float, base_y: float, w: float, d: float, upper_h: float) -> void:
	for sgn: float in [-1.0, 1.0]:
		var n_units := rng.randi_range(2, 4)
		for i in n_units:
			var uz := cz + rng.randf_range(-d * 0.36, d * 0.36)
			var uy := base_y + rng.randf_range(2.2, upper_h - 1.5)
			var ux: float = cx + sgn * (w * 0.5 + 0.28)
			MeshUtils.add_box(st_ac, Vector3(ux, uy, uz), Vector3(0.46, 0.58, 0.82))
			MeshUtils.add_box(st_metal, Vector3(ux + sgn * 0.24, uy, uz - 0.08), Vector3(0.04, 0.42, 0.46))


func _place_cc0_building(pick: Dictionary, base_center: Vector3, footprint: Vector2) -> bool:
	var ps: PackedScene = pick["sc"]
	if not ps:
		return false
	var sz: Vector3 = pick["sz"]
	var by: float = pick["by"]
	var is_tall: bool = pick["tall"]
	var inst := ps.instantiate() as Node3D
	var s: float
	if is_tall:
		# Dramatic proportioned skyscraper scaled wider so it fills the plaza pad handsomely
		var th := rng.randf_range(44.0, 56.0)
		s = th / maxf(sz.y, 0.1)
		inst.scale = Vector3(s * 1.45, s, s * 1.45)
		MeshUtils.add_box(st_plinth, base_center + Vector3(0, 0.12, 0), Vector3(footprint.x - 0.8, 0.24, footprint.y - 0.8))
	else:
		# Fit wide office nicely inside parcel lot
		s = minf((footprint.x * 0.94) / maxf(sz.x, 0.1), (footprint.y * 0.94) / maxf(sz.z, 0.1))
		s = clampf(s, 9.5, 19.5)
		inst.scale = Vector3(s, s, s)
	inst.position = Vector3(base_center.x, base_center.y - by * s, base_center.z)
	# Snap rotation to 90° grid so facades line up cleanly with the avenue!
	var rot := float(rng.randi() % 4) * PI * 0.5
	inst.rotation.y = rot
	add_child(inst)

	var cw := sz.x * s if (absf(cos(rot)) > 0.5) else sz.z * s
	var cd := sz.z * s if (absf(cos(rot)) > 0.5) else sz.x * s
	var ch := sz.y * s
	MeshUtils.add_collider_box(self, base_center + Vector3(0, ch * 0.5, 0), Vector3(cw * 0.92, ch, cd * 0.92))
	return true


func _place_dumpster(pos: Vector3, rot_y: float) -> void:
	if _sc_dumpster:
		var inst := _sc_dumpster.instantiate() as Node3D
		var s := 1.38 / 1.72
		inst.scale = Vector3(s, s, s)
		inst.position = pos + Vector3(0, 0.87 * s, 0)
		inst.rotation.y = rot_y
		add_child(inst)
		MeshUtils.add_collider_box(self, pos + Vector3(0, 0.65, 0), Vector3(1.9 if absf(cos(rot_y)) > 0.5 else 1.2, 1.3, 1.2 if absf(cos(rot_y)) > 0.5 else 1.9))
		return
	var xf := Transform3D(Basis(Vector3.UP, rot_y), pos + Vector3(0, 0.65, 0))
	MeshUtils.add_box_xform(st_alley_dumpster, xf, Vector3(1.9, 1.25, 1.15))
	MeshUtils.add_box_xform(st_metal, Transform3D(Basis(Vector3.UP, rot_y) * Basis(Vector3.RIGHT, 0.08), pos + Vector3(0, 1.32, 0)), Vector3(1.96, 0.12, 1.22))
	MeshUtils.add_collider_box(self, pos + Vector3(0, 0.65, 0), Vector3(1.9 if absf(cos(rot_y)) > 0.5 else 1.2, 1.3, 1.2 if absf(cos(rot_y)) > 0.5 else 1.9))
