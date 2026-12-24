class_name CityBuilder
extends Node3D

## Builds the 400x400 m ground plane, grid roads, sidewalks, curbs, crosswalks,
## lane markings, manhole covers, storm drains, and perimeter framing wall.

var assets: AssetLibrary


func build(p_assets: AssetLibrary) -> void:
	assets = p_assets
	var mat_asphalt := assets.make_road_mat("road_main", "asphalt_02", Color(0.66, 0.67, 0.70), 0.22, 0.52)
	var mat_sidewalk := assets.make_pbr_mat("sidewalk", "concrete_pavement", Color(0.72, 0.70, 0.67), 0.26, 0.86)
	var mat_curb := assets.make_pbr_mat("curb", "concrete_pavement", Color(0.56, 0.54, 0.51), 0.5, 0.90)
	var mat_marking_w := assets.make_simple_mat("mark_white", Color(0.76, 0.75, 0.72), 0.84)
	var mat_marking_y := assets.make_simple_mat("mark_yellow", Color(0.78, 0.60, 0.16), 0.84)
	var mat_manhole := assets.make_simple_mat("manhole", Color(0.22, 0.22, 0.24), 0.55, 0.6)
	var mat_rim := assets.make_pbr_mat("outer_ground", "asphalt_04", Color(0.68, 0.67, 0.65), 0.16, 0.9)
	var mat_wall := assets.make_pbr_mat("perimeter_wall", "grey_plaster_02", Color(0.72, 0.70, 0.67), 0.22, 0.85)
	var mat_dirt := assets.make_pbr_mat("distant_ground", "gravel_concrete", Color(0.55, 0.58, 0.52), 0.08, 0.95)

	# 1. Master asphalt road base + single huge ground physics plane at y = 0
	var st_road := MeshUtils.start_st()
	MeshUtils.add_flat_quad(st_road, Vector3(0, CityLayout.ROAD_Y, 0), CityLayout.WORLD_SIZE, CityLayout.WORLD_SIZE, Color.WHITE, 0.18)
	add_child(MeshUtils.make_mesh_instance(st_road, mat_asphalt, "AsphaltBase", false))
	MeshUtils.add_collider_box(self, Vector3(0, -0.5, 0), Vector3(CityLayout.WORLD_SIZE + 80.0, 1.0, CityLayout.WORLD_SIZE + 80.0))

	# Distant apron beyond the 400x400 district so horizon never shows raw sky void
	var st_apron := MeshUtils.start_st()
	for side in [
		[Vector3(0, -0.08, -320), 900.0, 240.0],
		[Vector3(0, -0.08, 320), 900.0, 240.0],
		[Vector3(-320, -0.08, 0), 240.0, 400.0],
		[Vector3(320, -0.08, 0), 240.0, 400.0],
	]:
		MeshUtils.add_flat_quad(st_apron, side[0], side[1], side[2], Color.WHITE, 0.08)
	add_child(MeshUtils.make_mesh_instance(st_apron, mat_dirt, "DistantApron", false))

	# 2. Raised Sidewalk slabs + Curbs for all 9 interior blocks
	var st_sw := MeshUtils.start_st()
	var st_curb := MeshUtils.start_st()
	var slab_total := CityLayout.BLOCK_SIZE + CityLayout.SIDEWALK_WIDTH * 2.0  # 76 m (from road edge to road edge!)
	var sy := CityLayout.SIDEWALK_Y

	for bx in 3:
		for bz in 3:
			var cx := CityLayout.BLOCK_CENTERS[bx]
			var cz := CityLayout.BLOCK_CENTERS[bz]
			var btype := CityLayout.block_type(bx, bz)
			var b_sy := 0.04 if btype == "gas" else sy
			# Sidewalk collar (76x76m slab raised to b_sy)
			MeshUtils.add_box(st_sw, Vector3(cx, b_sy * 0.5, cz), Vector3(slab_total, b_sy, slab_total), Color(0.82, 0.82, 0.82), Color.WHITE, 0.25)
			# Slightly darker chamfered curb border on all 4 edges
			var h := slab_total * 0.5
			if btype != "gas":
				MeshUtils.add_box(st_curb, Vector3(cx, sy * 0.5 + 0.005, cz - h + 0.14), Vector3(slab_total, sy + 0.01, 0.28), Color(0.7, 0.7, 0.7), Color.WHITE, 0.5)
				MeshUtils.add_box(st_curb, Vector3(cx, sy * 0.5 + 0.005, cz + h - 0.14), Vector3(slab_total, sy + 0.01, 0.28), Color(0.7, 0.7, 0.7), Color.WHITE, 0.5)
				MeshUtils.add_box(st_curb, Vector3(cx - h + 0.14, sy * 0.5 + 0.005, cz), Vector3(0.28, sy + 0.01, slab_total), Color(0.7, 0.7, 0.7), Color.WHITE, 0.5)
				MeshUtils.add_box(st_curb, Vector3(cx + h - 0.14, sy * 0.5 + 0.005, cz), Vector3(0.28, sy + 0.01, slab_total), Color(0.7, 0.7, 0.7), Color.WHITE, 0.5)
			MeshUtils.add_collider_box(self, Vector3(cx, b_sy * 0.5, cz), Vector3(slab_total, b_sy, slab_total))

	# Outer rim sidewalks & ground slabs (from ±142 out to ±200)
	var outer_rects := [
		Rect2(-200, -200, 400, 58),     # North
		Rect2(-200, 142, 400, 58),      # South
		Rect2(-200, -142, 58, 284),     # West
		Rect2(142, -142, 58, 284),      # East
	]
	for rc: Rect2 in outer_rects:
		var ccx: float = rc.position.x + rc.size.x * 0.5
		var ccz: float = rc.position.y + rc.size.y * 0.5
		MeshUtils.add_box(st_sw, Vector3(ccx, sy * 0.5, ccz), Vector3(rc.size.x, sy, rc.size.y), Color(0.84, 0.84, 0.84), Color.WHITE, 0.25)
		MeshUtils.add_collider_box(self, Vector3(ccx, sy * 0.5, ccz), Vector3(rc.size.x, sy, rc.size.y))

	# Outer curb strips facing road
	for r_end in [-142.0, 142.0]:
		var sgn := -1.0 if r_end < 0 else 1.0
		MeshUtils.add_box(st_curb, Vector3(0, sy * 0.5 + 0.005, r_end + sgn * 0.14), Vector3(284.0, sy + 0.01, 0.28), Color(0.7, 0.7, 0.7), Color.WHITE, 0.5)
		MeshUtils.add_box(st_curb, Vector3(r_end + sgn * 0.14, sy * 0.5 + 0.005, 0), Vector3(0.28, sy + 0.01, 284.0), Color(0.7, 0.7, 0.7), Color.WHITE, 0.5)

	add_child(MeshUtils.make_mesh_instance(st_sw, mat_sidewalk, "Sidewalks", false))
	add_child(MeshUtils.make_mesh_instance(st_curb, mat_curb, "Curbs", false))

	# Alley asphalt pads slightly darker inside rim so blocks feel cohesive
	var st_rim := MeshUtils.start_st()
	MeshUtils.add_flat_quad(st_rim, Vector3(0, sy + 0.008, -172), 380, 48, Color.WHITE, 0.16)
	MeshUtils.add_flat_quad(st_rim, Vector3(0, sy + 0.008, 172), 380, 48, Color.WHITE, 0.16)
	add_child(MeshUtils.make_mesh_instance(st_rim, mat_rim, "OuterPlinth", false))

	# 3. Road Markings (double yellow centerlines, white dashed edge/lane lines, crosswalks, stop bars)
	_build_road_markings(mat_marking_w, mat_marking_y, mat_manhole)

	# 4. Perimeter Concrete Retaining Wall / Seawall barrier at ±198 m so cars never fall off world
	var st_wall := MeshUtils.start_st()
	var wh := 2.4
	for seg in [
		[Vector3(0, wh * 0.5, -198.5), Vector3(400, wh, 3)],
		[Vector3(0, wh * 0.5, 198.5), Vector3(400, wh, 3)],
		[Vector3(-198.5, wh * 0.5, 0), Vector3(3, wh, 400)],
		[Vector3(198.5, wh * 0.5, 0), Vector3(3, wh, 400)],
	]:
		MeshUtils.add_box(st_wall, seg[0], seg[1], Color(0.65, 0.65, 0.65), Color.WHITE, 0.25)
		MeshUtils.add_collider_box(self, seg[0], seg[1])
	# Inner low bollards/barriers just outside road ends (±144m) so traffic stays inside grid
	for r: float in CityLayout.ROAD_CENTERS:
		for end_sign: float in [-1.0, 1.0]:
			var bz_pos: float = end_sign * 143.5
			MeshUtils.add_box(st_wall, Vector3(r, 0.65, bz_pos), Vector3(14.0, 1.3, 0.7), Color(0.75, 0.75, 0.75), Color.WHITE, 0.4)
			MeshUtils.add_collider_box(self, Vector3(r, 0.65, bz_pos), Vector3(14.0, 1.3, 0.7))
			MeshUtils.add_box(st_wall, Vector3(bz_pos, 0.65, r), Vector3(0.7, 1.3, 14.0), Color(0.75, 0.75, 0.75), Color.WHITE, 0.4)
			MeshUtils.add_collider_box(self, Vector3(bz_pos, 0.65, r), Vector3(0.7, 1.3, 14.0))
	add_child(MeshUtils.make_mesh_instance(st_wall, mat_wall, "PerimeterWalls", true))


func _build_road_markings(mat_w: Material, mat_y: Material, mat_mh: Material) -> void:
	var st_w := MeshUtils.start_st()
	var st_y := MeshUtils.start_st()
	var st_mh := MeshUtils.start_st()
	var my := CityLayout.MARKING_Y

	# Road segments between intersections (3 spans along X, 3 spans along Z)
	for r in CityLayout.ROAD_CENTERS:
		for span_idx in 3:
			var a := CityLayout.ROAD_CENTERS[span_idx] + CityLayout.SIDEWALK_HALF + 0.5
			var b := CityLayout.ROAD_CENTERS[span_idx + 1] - CityLayout.SIDEWALK_HALF - 0.5
			var mid := (a + b) * 0.5
			var length := b - a  # ~67 m

			# East-West road (z = r)
			# Double yellow center line
			MeshUtils.add_flat_quad(st_y, Vector3(mid, my, r - 0.14), length, 0.13)
			MeshUtils.add_flat_quad(st_y, Vector3(mid, my, r + 0.14), length, 0.13)
			# Parking strip white edge line
			MeshUtils.add_flat_quad(st_w, Vector3(mid, my, r - 4.7), length, 0.12)
			MeshUtils.add_flat_quad(st_w, Vector3(mid, my, r + 4.7), length, 0.12)
			# Manhole covers along road
			MeshUtils.add_cylinder(st_mh, Vector3(mid - 16.0, 0.005, r + 1.6), 0.42, 0.42, 0.02, 10)
			MeshUtils.add_cylinder(st_mh, Vector3(mid + 18.0, 0.005, r - 1.7), 0.42, 0.42, 0.02, 10)

			# North-South road (x = r)
			MeshUtils.add_flat_quad(st_y, Vector3(r - 0.14, my, mid), 0.13, length)
			MeshUtils.add_flat_quad(st_y, Vector3(r + 0.14, my, mid), 0.13, length)
			MeshUtils.add_flat_quad(st_w, Vector3(r - 4.7, my, mid), 0.12, length)
			MeshUtils.add_flat_quad(st_w, Vector3(r + 4.7, my, mid), 0.12, length)
			MeshUtils.add_cylinder(st_mh, Vector3(r + 1.6, 0.005, mid - 12.0), 0.42, 0.42, 0.02, 10)

			# Stop bars & zebra crosswalks at both ends of segment
			for end_pos: float in [a, b]:
				var dir_in: float = 1.0 if end_pos == a else -1.0
				var bar_pos: float = end_pos + dir_in * 0.4
				# EW crosswalk + stop bar
				MeshUtils.add_flat_quad(st_w, Vector3(bar_pos + dir_in * 1.4, my, r + (CityLayout.LANE_OFFSET if dir_in < 0 else -CityLayout.LANE_OFFSET)), 0.42, 4.2)
				for s in range(-5, 6):
					MeshUtils.add_flat_quad(st_w, Vector3(end_pos - dir_in * 1.9, my, r + float(s) * 1.15), 2.8, 0.56)
				# NS crosswalk + stop bar
				MeshUtils.add_flat_quad(st_w, Vector3(r + (CityLayout.LANE_OFFSET if dir_in > 0 else -CityLayout.LANE_OFFSET), my, bar_pos + dir_in * 1.4), 4.2, 0.42)
				for s in range(-5, 6):
					MeshUtils.add_flat_quad(st_w, Vector3(r + float(s) * 1.15, my, end_pos - dir_in * 1.9), 0.56, 2.8)

	# Outer stub road lines leading into perimeter barriers
	for r: float in CityLayout.ROAD_CENTERS:
		for end_sign: float in [-1.0, 1.0]:
			var start_p: float = end_sign * 142.0
			var stub_c: float = start_p + end_sign * 0.8
			MeshUtils.add_flat_quad(st_y, Vector3(stub_c, my, r - 0.14), 1.6, 0.12)
			MeshUtils.add_flat_quad(st_y, Vector3(stub_c, my, r + 0.14), 1.6, 0.12)

	add_child(MeshUtils.make_mesh_instance(st_w, mat_w, "RoadMarkingsWhite", false))
	add_child(MeshUtils.make_mesh_instance(st_y, mat_y, "RoadMarkingsYellow", false))
	add_child(MeshUtils.make_mesh_instance(st_mh, mat_mh, "Manholes", false))
