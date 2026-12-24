class_name LandmarksBuilder
extends Node3D

## Builds the 3 signature district landmarks:
## 1) Solmar Central Park (0, 0): lawns, diagonal paved walkways, circular fountain plaza, gazebo, flower beds, benches, lights.
## 2) Solmar Gas Station & Convenience Market (0, +90): drive-through illuminated canopy, 4 pump islands, bollards, price totem, market shop, car wash.
## 3) Surface Parking Lot + Classic Diner (-90, 0): painted stalls, wheel stops, toll booth, diner with neon awning, light poles.

var assets: AssetLibrary
var day_night: DayNightController


func build(p_assets: AssetLibrary, p_day_night: DayNightController) -> void:
	assets = p_assets
	day_night = p_day_night
	_build_central_park(Vector3(0, CityLayout.SIDEWALK_Y, 0))
	_build_gas_station(Vector3(0, 0.04, 90))
	_build_parking_lot_and_diner(Vector3(-90, CityLayout.SIDEWALK_Y, 0))


func _build_central_park(center: Vector3) -> void:
	var mat_grass := assets.make_pbr_mat("park_grass", "grass_ground", Color(0.46, 0.56, 0.36), 0.18, 0.94)
	var mat_paver := assets.make_pbr_mat("park_paver", "square_concrete_pavers", Color(0.64, 0.62, 0.58), 0.14, 0.86)
	var mat_stone := assets.make_pbr_mat("park_stone", "concrete_pavement", Color(0.56, 0.54, 0.50), 0.32, 0.88)
	var mat_water := assets.make_simple_mat("park_water", Color(0.06, 0.22, 0.28), 0.03, 0.55)
	var mat_wood := assets.make_pbr_mat("park_wood", "wood_planks", Color(0.82, 0.68, 0.54), 0.55, 0.78)
	var mat_flower1 := assets.make_simple_mat("flower_coral", Color(0.88, 0.34, 0.38), 0.8)
	var mat_flower2 := assets.make_simple_mat("flower_gold", Color(0.96, 0.78, 0.22), 0.8)

	var st_grass := MeshUtils.start_st()
	var st_paver := MeshUtils.start_st()
	var st_stone := MeshUtils.start_st()
	var st_wood := MeshUtils.start_st()
	var st_fl1 := MeshUtils.start_st()
	var st_fl2 := MeshUtils.start_st()

	# Lush grass lawn quadrants inside the 68x68 m park
	MeshUtils.add_flat_quad(st_grass, center + Vector3(0, 0.02, 0), 66.0, 66.0, Color.WHITE, 0.2)

	# Cross walkways + diagonal walkways + central circular plaza
	MeshUtils.add_flat_quad(st_paver, center + Vector3(0, 0.04, 0), 68.0, 6.2)
	MeshUtils.add_flat_quad(st_paver, center + Vector3(0, 0.04, 0), 6.2, 68.0)
	MeshUtils.add_cylinder(st_paver, center + Vector3(0, 0.0, 0), 12.2, 12.2, 0.055, 24)

	# Low decorative perimeter stone garden walls with openings at the 4 walkway entrances
	for sgn in [-1.0, 1.0]:
		for off in [-18.5, 18.5]:
			MeshUtils.add_box(st_stone, center + Vector3(off, 0.32, sgn * 33.0), Vector3(26.0, 0.64, 0.55))
			MeshUtils.add_collider_box(self, center + Vector3(off, 0.32, sgn * 33.0), Vector3(26.0, 0.64, 0.55))
			MeshUtils.add_box(st_stone, center + Vector3(sgn * 33.0, 0.32, off), Vector3(0.55, 0.64, 26.0))
			MeshUtils.add_collider_box(self, center + Vector3(sgn * 33.0, 0.32, off), Vector3(0.55, 0.64, 26.0))

	# Central tiered stone fountain with shimmering water basin
	MeshUtils.add_cylinder(st_stone, center + Vector3(0, 0.05, 0), 4.9, 4.7, 0.72, 20)
	MeshUtils.add_collider_box(self, center + Vector3(0, 0.45, 0), Vector3(8.5, 0.9, 8.5))
	var st_water := MeshUtils.start_st()
	MeshUtils.add_cylinder(st_water, center + Vector3(0, 0.68, 0), 4.35, 4.35, 0.06, 20)
	add_child(MeshUtils.make_mesh_instance(st_water, mat_water, "FountainWater", false))
	MeshUtils.add_cylinder(st_stone, center + Vector3(0, 0.5, 0), 1.15, 0.75, 2.2, 14)
	MeshUtils.add_cylinder(st_stone, center + Vector3(0, 2.35, 0), 0.35, 1.95, 0.38, 16)
	MeshUtils.add_cylinder(st_stone, center + Vector3(0, 2.65, 0), 0.42, 0.25, 1.1, 10)

	# Wooden pergola / gazebo on NE lawn quadrant
	var gz := center + Vector3(17.5, 0.0, -17.5)
	MeshUtils.add_flat_quad(st_paver, gz + Vector3(0, 0.05, 0), 9.0, 9.0)
	for lx in [-3.4, 3.4]:
		for lz in [-3.4, 3.4]:
			MeshUtils.add_box(st_wood, gz + Vector3(lx, 1.75, lz), Vector3(0.32, 3.5, 0.32))
	MeshUtils.add_box(st_wood, gz + Vector3(0, 3.55, -3.4), Vector3(7.8, 0.28, 0.28))
	MeshUtils.add_box(st_wood, gz + Vector3(0, 3.55, 3.4), Vector3(7.8, 0.28, 0.28))
	for i in range(-3, 4):
		MeshUtils.add_box(st_wood, gz + Vector3(float(i) * 1.15, 3.82, 0), Vector3(0.18, 0.22, 8.0))

	# Colorful raised flower beds flanking central plaza
	for fx in [-11.5, 11.5]:
		for fz in [-11.5, 11.5]:
			var fc := center + Vector3(fx, 0.0, fz)
			MeshUtils.add_box(st_stone, fc + Vector3(0, 0.22, 0), Vector3(5.2, 0.44, 2.4))
			var fst := st_fl1 if (fx * fz > 0) else st_fl2
			MeshUtils.add_box(fst, fc + Vector3(0, 0.50, 0), Vector3(4.6, 0.22, 1.8))

	# 8 Park benches arranged gracefully around the circular fountain plaza
	for i in 8:
		var ang := float(i) * TAU / 8.0 + PI * 0.125
		var bp := center + Vector3(cos(ang) * 9.5, 0.05, sin(ang) * 9.5)
		var rot := -ang - PI * 0.5
		_add_bench(st_wood, st_stone, bp, rot)

	add_child(MeshUtils.make_mesh_instance(st_grass, mat_grass, "ParkGrass", false))
	add_child(MeshUtils.make_mesh_instance(st_paver, mat_paver, "ParkPavers", false))
	add_child(MeshUtils.make_mesh_instance(st_stone, mat_stone, "ParkStone", true))
	add_child(MeshUtils.make_mesh_instance(st_wood, mat_wood, "ParkWood", true))
	add_child(MeshUtils.make_mesh_instance(st_fl1, mat_flower1, "ParkFlowers1", false))
	add_child(MeshUtils.make_mesh_instance(st_fl2, mat_flower2, "ParkFlowers2", false))


func _build_gas_station(center: Vector3) -> void:
	var mat_pad := assets.make_road_mat("gas_pad", "asphalt_04", Color(0.62, 0.62, 0.65), 0.18, 0.38)
	var mat_white := assets.make_pbr_mat("gas_white", "grey_plaster_02", Color(0.72, 0.71, 0.69), 0.42, 0.62, 0.18)
	var mat_accent := assets.make_pbr_mat("gas_accent", "corrugated_iron", Color(0.62, 0.22, 0.14), 0.48, 0.44, 0.42)
	var mat_glow := assets.make_simple_mat("gas_glow", Color(0.95, 0.92, 0.86), 0.22, 0.0, Color(1.0, 0.88, 0.68), 0.95)
	day_night.sign_emit_mats.append(mat_glow)
	var mat_dark := assets.make_pbr_mat("gas_dark", "corrugated_iron", Color(0.16, 0.17, 0.19), 0.45, 0.48, 0.72)
	var mat_glass := assets.make_simple_mat("gas_glass", Color(0.08, 0.12, 0.15), 0.08, 0.65, Color(1.0, 0.72, 0.36), 0.28)
	day_night.sign_emit_mats.append(mat_glass)
	var mat_yellow := assets.make_simple_mat("gas_bollard", Color(0.94, 0.74, 0.14), 0.5, 0.2)

	var st_pad := MeshUtils.start_st()
	var st_w := MeshUtils.start_st()
	var st_acc := MeshUtils.start_st()
	var st_glow := MeshUtils.start_st()
	var st_dark := MeshUtils.start_st()
	var st_glass := MeshUtils.start_st()
	var st_yel := MeshUtils.start_st()

	# Smooth open concrete/asphalt forecourt
	MeshUtils.add_flat_quad(st_pad, center + Vector3(0, 0.012, 0), 74.0, 74.0, Color.WHITE, 0.2)

	# Large drive-through canopy over 4 fuel islands
	var canopy_c := center + Vector3(-4.0, 0.0, -4.0)
	MeshUtils.add_box(st_w, canopy_c + Vector3(0, 5.5, 0), Vector3(28.0, 0.65, 16.0))
	MeshUtils.add_box(st_acc, canopy_c + Vector3(0, 5.9, 0), Vector3(28.2, 0.42, 16.2))
	# Recessed recessed LED strips under canopy instead of blinding white ceiling sheet
	for lz in [-3.5, 0.0, 3.5]:
		MeshUtils.add_box(st_glow, canopy_c + Vector3(0, 5.15, lz), Vector3(22.0, 0.06, 0.45))

	# 4 canopy steel columns
	for lx in [-9.5, 9.5]:
		for lz in [-5.0, 5.0]:
			MeshUtils.add_cylinder(st_w, canopy_c + Vector3(lx, 0, lz), 0.36, 0.36, 5.4, 10)
			MeshUtils.add_collider_box(self, canopy_c + Vector3(lx, 2.7, lz), Vector3(0.75, 5.4, 0.75))

	# 4 Fuel pump islands with pumps + protective yellow bollards
	for ix in [-8.0, 0.0, 8.0]:
		var ic := canopy_c + Vector3(ix, 0, 0)
		MeshUtils.add_box(st_w, ic + Vector3(0, 0.14, 0), Vector3(1.8, 0.28, 7.2))
		for pz in [-2.0, 2.0]:
			var pp := ic + Vector3(0, 0.28, pz)
			if ResourceLoader.exists("res://assets/models/cc0/gas_pump.glb"):
				var gp_sc := load("res://assets/models/cc0/gas_pump.glb") as PackedScene
				var gp := gp_sc.instantiate() as Node3D
				var s := 2.15 / 1.91
				gp.scale = Vector3(s, s, s)
				gp.position = pp + Vector3(0, 0.96 * s, 0)
				gp.rotation.y = PI * 0.5
				add_child(gp)
			else:
				MeshUtils.add_box(st_w, pp + Vector3(0, 1.0, 0), Vector3(0.85, 2.0, 0.58))
				MeshUtils.add_box(st_acc, pp + Vector3(0, 1.92, 0), Vector3(0.95, 0.35, 0.68))
				MeshUtils.add_box(st_dark, pp + Vector3(0, 1.25, 0.30), Vector3(0.56, 0.42, 0.04))
				MeshUtils.add_box(st_dark, pp + Vector3(0, 1.25, -0.30), Vector3(0.56, 0.42, 0.04))
			MeshUtils.add_collider_box(self, pp + Vector3(0, 1.0, 0), Vector3(0.9, 2.0, 0.65))
		for bz in [-3.4, 3.4]:
			MeshUtils.add_cylinder(st_yel, ic + Vector3(0, 0, bz), 0.12, 0.12, 0.95, 8)

	# Illuminated "SOLMAR FUEL" canopy signs on BOTH North (-Z) and South (+Z) faces
	for sgn: float in [-1.0, 1.0]:
		var lbl := Label3D.new()
		lbl.text = "SOLMAR FUEL"
		lbl.font_size = 76
		lbl.pixel_size = 0.015
		lbl.modulate = Color(1.0, 0.96, 0.85)
		lbl.outline_size = 10
		lbl.outline_modulate = Color(0.25, 0.08, 0.04)
		lbl.shaded = false
		lbl.position = canopy_c + Vector3(0, 5.95, sgn * 8.2)
		lbl.rotation = Vector3(0, PI if sgn < 0.0 else 0.0, 0)
		add_child(lbl)

	# Drive-through guide stripes painted on gas forecourt
	for gx in [-12.0, -4.0, 4.0]:
		MeshUtils.add_flat_quad(st_yel, canopy_c + Vector3(gx, 0.03, 0), 0.14, 15.0)
	for px_row in [-15.0, -11.0, -7.0, 13.0, 17.0]:
		MeshUtils.add_flat_quad(st_w, center + Vector3(px_row, 0.03, 12.0), 0.12, 4.6)

	var totem := center + Vector3(-28.0, 0.0, -24.0)
	MeshUtils.add_box(st_dark, totem + Vector3(0, 4.4, 0), Vector3(0.7, 8.8, 0.7))
	MeshUtils.add_box(st_acc, totem + Vector3(0, 7.6, 0), Vector3(3.6, 2.6, 0.6))
	MeshUtils.add_box(st_glow, totem + Vector3(0, 7.2, 0.34), Vector3(3.0, 1.4, 0.05))
	MeshUtils.add_collider_box(self, totem + Vector3(0, 4.4, 0), Vector3(0.9, 8.8, 0.9))
	var p_lbl := Label3D.new()
	p_lbl.text = "SOLMAR\n3.49  3.79"
	p_lbl.font_size = 48
	p_lbl.pixel_size = 0.011
	p_lbl.modulate = Color(0.18, 0.12, 0.08)
	p_lbl.shaded = false
	p_lbl.position = totem + Vector3(0, 7.25, 0.39)
	add_child(p_lbl)

	# Convenience store market at South-East side of lot
	var shop_c := center + Vector3(4.0, 0.0, 20.5)
	MeshUtils.add_box(st_w, shop_c + Vector3(0, 2.4, 0), Vector3(26.0, 4.8, 12.0))
	MeshUtils.add_box(st_acc, shop_c + Vector3(0, 4.65, 0), Vector3(26.4, 0.55, 12.4))
	MeshUtils.add_box(st_glass, shop_c + Vector3(0, 1.75, -6.08), Vector3(20.0, 2.5, 0.08))
	MeshUtils.add_collider_box(self, shop_c + Vector3(0, 2.4, 0), Vector3(26.0, 4.8, 12.0))
	var s_lbl := Label3D.new()
	s_lbl.text = "QUICK MARKET"
	s_lbl.font_size = 64
	s_lbl.pixel_size = 0.012
	s_lbl.modulate = Color(1.0, 0.88, 0.52)
	s_lbl.shaded = false
	s_lbl.position = shop_c + Vector3(0, 4.05, -6.28)
	s_lbl.rotation = Vector3(0, PI, 0)
	add_child(s_lbl)

	# Car Wash Bay on East edge
	var cw := center + Vector3(24.0, 0.0, -4.0)
	MeshUtils.add_box(st_w, cw + Vector3(0, 2.3, -6.5), Vector3(11.0, 4.6, 1.0))
	MeshUtils.add_box(st_w, cw + Vector3(0, 2.3, 6.5), Vector3(11.0, 4.6, 1.0))
	MeshUtils.add_box(st_acc, cw + Vector3(0, 4.7, 0), Vector3(11.4, 0.55, 14.4))
	MeshUtils.add_collider_box(self, cw + Vector3(0, 2.3, -6.5), Vector3(11.0, 4.6, 1.0))
	MeshUtils.add_collider_box(self, cw + Vector3(0, 2.3, 6.5), Vector3(11.0, 4.6, 1.0))

	# Small warm light under gas canopy at night
	var canopy_light := OmniLight3D.new()
	canopy_light.position = canopy_c + Vector3(0, 4.4, 0)
	canopy_light.light_color = Color(1.0, 0.92, 0.78)
	canopy_light.light_energy = 2.4
	canopy_light.omni_range = 24.0
	canopy_light.shadow_enabled = false
	add_child(canopy_light)

	add_child(MeshUtils.make_mesh_instance(st_pad, mat_pad, "GasPad", false))
	add_child(MeshUtils.make_mesh_instance(st_w, mat_white, "GasWhite", true))
	add_child(MeshUtils.make_mesh_instance(st_acc, mat_accent, "GasAccent", true))
	add_child(MeshUtils.make_mesh_instance(st_glow, mat_glow, "GasGlow", false))
	add_child(MeshUtils.make_mesh_instance(st_dark, mat_dark, "GasDark", true))
	add_child(MeshUtils.make_mesh_instance(st_glass, mat_glass, "GasGlass", false))
	add_child(MeshUtils.make_mesh_instance(st_yel, mat_yellow, "GasBollards", true))


func _build_parking_lot_and_diner(center: Vector3) -> void:
	var mat_lot := assets.make_pbr_mat("lot_asphalt", "asphalt_04", Color(0.68, 0.68, 0.70), 0.2, 0.9)
	var mat_line := assets.make_simple_mat("lot_line", Color(0.92, 0.88, 0.68), 0.78)
	var mat_conc := assets.make_pbr_mat("lot_conc", "concrete_pavement", Color(0.76, 0.74, 0.70), 0.4, 0.88)
	var mat_diner_wall := assets.make_pbr_mat("diner_wall", "painted_plaster_wall", Color(0.92, 0.89, 0.82), 0.28, 0.78)
	var mat_diner_teal := assets.make_simple_mat("diner_teal", Color(0.14, 0.56, 0.58), 0.35, 0.25)
	var mat_neon := assets.make_simple_mat("diner_neon", Color(1.0, 0.34, 0.46), 0.2, 0.0, Color(1.0, 0.28, 0.42), 2.4)
	day_night.sign_emit_mats.append(mat_neon)
	var mat_win := assets.make_simple_mat("diner_win", Color(0.32, 0.28, 0.20), 0.12, 0.45, Color(1.0, 0.78, 0.42), 1.0)
	day_night.sign_emit_mats.append(mat_win)

	var st_lot := MeshUtils.start_st()
	var st_line := MeshUtils.start_st()
	var st_conc := MeshUtils.start_st()
	var st_dw := MeshUtils.start_st()
	var st_dt := MeshUtils.start_st()
	var st_neon := MeshUtils.start_st()
	var st_win := MeshUtils.start_st()

	MeshUtils.add_flat_quad(st_lot, center + Vector3(0, 0.012, 0), 66.0, 66.0, Color.WHITE, 0.18)

	# Low perimeter curbing with open drive entrances on East and South
	for seg in [
		[Vector3(-18, 0.28, -32.6), Vector3(30, 0.56, 0.6)],
		[Vector3(18, 0.28, -32.6), Vector3(30, 0.56, 0.6)],
		[Vector3(-32.6, 0.28, 0), Vector3(0.6, 0.56, 65.0)],
		[Vector3(-18, 0.28, 32.6), Vector3(30, 0.56, 0.6)],
		[Vector3(18, 0.28, 32.6), Vector3(30, 0.56, 0.6)],
		[Vector3(32.6, 0.28, -18), Vector3(0.6, 0.56, 29.0)],
		[Vector3(32.6, 0.28, 18), Vector3(0.6, 0.56, 29.0)],
	]:
		MeshUtils.add_box(st_conc, center + seg[0], seg[1])
		MeshUtils.add_collider_box(self, center + seg[0], seg[1])

	# Painted parking stall rows + wheel stops
	for row_z in [-22.0, -4.0, 14.0]:
		for i in range(-4, 5):
			var sx := float(i) * 3.8 - 6.0
			if sx < -27.0 or sx > 14.0:
				continue
			MeshUtils.add_flat_quad(st_line, center + Vector3(sx - 1.9, 0.025, row_z), 0.14, 5.4)
			MeshUtils.add_box(st_conc, center + Vector3(sx, 0.09, row_z - 2.3), Vector3(2.2, 0.18, 0.24))

	# Small toll booth near East entrance
	var tb := center + Vector3(27.0, 0.0, 0.0)
	MeshUtils.add_box(st_dw, tb + Vector3(0, 1.35, 0), Vector3(2.2, 2.7, 2.2))
	MeshUtils.add_box(st_dt, tb + Vector3(0, 2.8, 0), Vector3(2.6, 0.3, 2.6))
	MeshUtils.add_box(st_win, tb + Vector3(0, 1.65, 0), Vector3(2.28, 0.95, 1.6))
	MeshUtils.add_collider_box(self, tb + Vector3(0, 1.35, 0), Vector3(2.2, 2.7, 2.2))

	# Classic retro coastal corner diner on East-North edge (faces avenue)
	var dn := center + Vector3(22.0, 0.0, -20.0)
	MeshUtils.add_box(st_dw, dn + Vector3(0, 2.2, 0), Vector3(16.0, 4.4, 12.0))
	MeshUtils.add_box(st_dt, dn + Vector3(0, 4.5, 0), Vector3(16.8, 0.6, 12.8))
	MeshUtils.add_box(st_neon, dn + Vector3(0, 4.52, 6.45), Vector3(16.6, 0.16, 0.12))
	MeshUtils.add_box(st_neon, dn + Vector3(8.45, 4.52, 0), Vector3(0.12, 0.16, 12.6))
	MeshUtils.add_box(st_win, dn + Vector3(0, 1.85, 6.08), Vector3(13.0, 2.0, 0.08))
	MeshUtils.add_box(st_win, dn + Vector3(8.08, 1.85, 0), Vector3(0.08, 2.0, 9.2))
	MeshUtils.add_collider_box(self, dn + Vector3(0, 2.2, 0), Vector3(16.0, 4.4, 12.0))

	var d_lbl := Label3D.new()
	d_lbl.text = "SOLMAR DINER"
	d_lbl.font_size = 64
	d_lbl.pixel_size = 0.011
	d_lbl.modulate = Color(1.0, 0.42, 0.56)
	d_lbl.shaded = false
	d_lbl.position = dn + Vector3(0, 5.15, 6.5)
	add_child(d_lbl)

	add_child(MeshUtils.make_mesh_instance(st_lot, mat_lot, "ParkingLotPad", false))
	add_child(MeshUtils.make_mesh_instance(st_line, mat_line, "ParkingLines", false))
	add_child(MeshUtils.make_mesh_instance(st_conc, mat_conc, "ParkingConcrete", true))
	add_child(MeshUtils.make_mesh_instance(st_dw, mat_diner_wall, "DinerWalls", true))
	add_child(MeshUtils.make_mesh_instance(st_dt, mat_diner_teal, "DinerTeal", true))
	add_child(MeshUtils.make_mesh_instance(st_neon, mat_neon, "DinerNeon", false))
	add_child(MeshUtils.make_mesh_instance(st_win, mat_win, "DinerWindows", false))


func _add_bench(st_w: SurfaceTool, st_m: SurfaceTool, pos: Vector3, rot_y: float) -> void:
	if ResourceLoader.exists("res://assets/models/painted_wooden_bench/painted_wooden_bench.gltf"):
		var bsc := load("res://assets/models/painted_wooden_bench/painted_wooden_bench.gltf") as PackedScene
		var inst := bsc.instantiate() as Node3D
		inst.position = pos
		inst.rotation.y = rot_y
		inst.scale = Vector3(1.5, 1.5, 1.5)
		add_child(inst)
		return
	var xf := Transform3D(Basis(Vector3.UP, rot_y), pos)
	MeshUtils.add_box_xform(st_w, xf * Transform3D(Basis(), Vector3(0, 0.48, 0)), Vector3(2.1, 0.08, 0.55))
	MeshUtils.add_box_xform(st_w, xf * Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0, 0.84, -0.22)), Vector3(2.1, 0.46, 0.08))
	MeshUtils.add_box_xform(st_m, xf * Transform3D(Basis(), Vector3(-0.85, 0.24, 0)), Vector3(0.12, 0.48, 0.48))
	MeshUtils.add_box_xform(st_m, xf * Transform3D(Basis(), Vector3(0.85, 0.24, 0)), Vector3(0.12, 0.48, 0.48))
