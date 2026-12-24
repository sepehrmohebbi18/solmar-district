class_name CarMeshBuilder
extends RefCounted

## Loads real CC0/CC-BY photorealistic GLB vehicles for all 7 car types:
##   coupe    -> Khronos CarConcept.glb (CC-BY 4.0)
##   sedan, suv, police, taxi, pickup, hatchback -> CC0 1.0 realistic GLBs (assets/models/cc0/)
## Convention: car root forward = -Z, ground = y=0, tires flush at y=0.

const CC0_BASE := "res://assets/models/cc0/"
const CAR_LENGTHS := {
	"sedan": 4.58,
	"suv": 4.74,
	"police": 4.68,
	"taxi": 4.58,
	"pickup": 5.05,
	"hatchback": 4.06,
}
# All mint.gg CC0 cars face +Z natively -> rotate PI so forward points along -Z
static var _cc0_yaw_fix: float = PI
static var _scene_cache: Dictionary = {}


static func build_car(car_type: String, paint_color: Color) -> Dictionary:
	if car_type == "coupe" and ResourceLoader.exists("res://assets/models/car_concept.glb"):
		return _build_khronos_coupe(paint_color)
	var glb_path := CC0_BASE + car_type + ".glb"
	if not ResourceLoader.exists(glb_path):
		glb_path = CC0_BASE + "sedan.glb"
	if ResourceLoader.exists(glb_path):
		return _build_cc0_car(car_type, glb_path)
	return _build_khronos_coupe(paint_color)


static func _get_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path]
	var ps := load(path) as PackedScene
	_scene_cache[path] = ps
	return ps


static func _build_cc0_car(car_type: String, path: String) -> Dictionary:
	var root := Node3D.new()
	root.name = "CarVisual_" + car_type
	var sc_res := _get_scene(path)
	var inst := sc_res.instantiate() as Node3D
	var aabb := _calc_aabb(inst, Transform3D.IDENTITY)
	var nat_len := maxf(aabb.size.z, 0.1)
	var target_len: float = float(CAR_LENGTHS.get(car_type, 4.58))
	var s := target_len / nat_len
	inst.scale = Vector3(s, s, s)
	inst.rotation.y = _cc0_yaw_fix
	# Center XZ and rest bottom flush at y=0
	var cx := (aabb.position.x + aabb.size.x * 0.5) * s
	var cz := (aabb.position.z + aabb.size.z * 0.5) * s
	var bot_y := aabb.position.y * s
	if absf(_cc0_yaw_fix) > 1.0:
		cx = -cx
		cz = -cz
	inst.position = Vector3(-cx, -bot_y, -cz)
	root.add_child(inst)

	# Subtle clearcoat polish boost on vehicle meshes for crisp Forward+ SSR reflections!
	_enhance_car_materials(inst)

	var body_w := aabb.size.x * s
	var body_h := aabb.size.y * s
	var body_l := aabb.size.z * s

	var headlight_mat := _emit_mat(Color(1.0, 0.96, 0.88), 0.35)
	var taillight_mat := _emit_mat(Color(1.0, 0.10, 0.08), 0.35)
	var police_red_mat: StandardMaterial3D = null
	var police_blue_mat: StandardMaterial3D = null

	# Only add dynamic flashing lightbar lenses flush onto police cruiser roof
	# (mint.gg cars already have sculpted painted headlights & taillights — zero protruding box ears!)
	if car_type == "police":
		police_red_mat = _emit_mat(Color(1.0, 0.10, 0.10), 4.8)
		police_blue_mat = _emit_mat(Color(0.10, 0.42, 1.0), 4.8)
		var st_pr := _st()
		var st_pb := _st()
		_add_box(st_pr, Vector3(-0.28, body_h - 0.06, -0.02), Vector3(0.40, 0.09, 0.16))
		_add_box(st_pb, Vector3(0.28, body_h - 0.06, -0.02), Vector3(0.40, 0.09, 0.16))
		root.add_child(_commit_mi(st_pr, police_red_mat, "PoliceRed"))
		root.add_child(_commit_mi(st_pb, police_blue_mat, "PoliceBlue"))

	var wr := 0.35
	var empty_wheels: Array[Node3D] = []
	var wheel_offsets: Array[Vector3] = [
		Vector3(-body_w * 0.44, wr, -body_l * 0.30),
		Vector3(body_w * 0.44, wr, -body_l * 0.30),
		Vector3(-body_w * 0.44, wr, body_l * 0.30),
		Vector3(body_w * 0.44, wr, body_l * 0.30),
	]

	return {
		"root": root,
		"wheels": empty_wheels,
		"wheel_offsets": wheel_offsets,
		"wheel_radius": wr,
		"headlight_mat": headlight_mat,
		"taillight_mat": taillight_mat,
		"police_red_mat": police_red_mat,
		"police_blue_mat": police_blue_mat,
		"body_size": Vector3(body_w, body_h, body_l),
	}


static func _build_khronos_coupe(paint_color: Color) -> Dictionary:
	var root := Node3D.new()
	root.name = "CarVisual_coupe_hq"
	var inst := _get_scene("res://assets/models/car_concept.glb").instantiate() as Node3D
	var sc := 0.86
	inst.scale = Vector3(sc, sc, sc)
	inst.rotation.y = PI
	inst.position = Vector3(0.0, 0.16 * sc, 0.0)
	root.add_child(inst)

	var paint_mat := StandardMaterial3D.new()
	paint_mat.albedo_color = paint_color
	paint_mat.roughness = 0.14
	paint_mat.metallic = 0.58
	paint_mat.clearcoat_enabled = true
	paint_mat.clearcoat = 1.0
	paint_mat.clearcoat_roughness = 0.05

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.03, 0.05, 0.07, 0.86)
	glass_mat.roughness = 0.04
	glass_mat.metallic = 0.88
	glass_mat.clearcoat_enabled = true
	glass_mat.clearcoat = 1.0
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var headlight_mat := _emit_mat(Color(1.0, 0.96, 0.88), 0.35)
	var taillight_mat := _emit_mat(Color(1.0, 0.10, 0.08), 0.35)
	_apply_concept_mats(inst, paint_mat, glass_mat, headlight_mat, taillight_mat)

	var wheel_offsets: Array[Vector3] = [
		Vector3(-0.84, 0.33, -1.13),
		Vector3(0.84, 0.33, -1.13),
		Vector3(-0.84, 0.33, 1.28),
		Vector3(0.84, 0.33, 1.28),
	]
	var empty_wheels: Array[Node3D] = []

	return {
		"root": root,
		"wheels": empty_wheels,
		"wheel_offsets": wheel_offsets,
		"wheel_radius": 0.34,
		"headlight_mat": headlight_mat,
		"taillight_mat": taillight_mat,
		"police_red_mat": null,
		"police_blue_mat": null,
		"body_size": Vector3(2.10, 1.24, 4.18),
	}


static func _apply_concept_mats(node: Node, paint_mat: Material, glass_mat: Material, hl_mat: Material, tl_mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var nm := str(mi.name)
		var mat_name := ""
		if mi.mesh and mi.mesh.get_surface_count() > 0:
			var sm := mi.mesh.surface_get_material(0)
			if sm:
				mat_name = str(sm.resource_name)
		if nm == "BodyHeadlights" or mat_name == "Headlight":
			mi.material_override = hl_mat
		elif nm == "BodyTaillights" or mat_name == "Brakelight":
			mi.material_override = tl_mat
		elif mat_name == "Glass" or "Window" in nm or "Windshield" == nm.replace("Body", ""):
			if not ("Gasket" in nm or "Wiper" in nm):
				mi.material_override = glass_mat
		elif mat_name == "Paint 1 Carmine":
			mi.material_override = paint_mat
	for ch in node.get_children():
		_apply_concept_mats(ch, paint_mat, glass_mat, hl_mat, tl_mat)


static func _enhance_car_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for i in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(i)
				if m is StandardMaterial3D:
					var dm := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					dm.roughness = minf(dm.roughness, 0.36)
					dm.clearcoat_enabled = true
					dm.clearcoat = 0.65
					dm.clearcoat_roughness = 0.14
					mi.set_surface_override_material(i, dm)
	for ch in node.get_children():
		_enhance_car_materials(ch)


static func _calc_aabb(node: Node, xf: Transform3D) -> AABB:
	var cur := xf
	if node is Node3D:
		cur = xf * (node as Node3D).transform
	var out := AABB()
	var has := false
	if node is MeshInstance3D and (node as MeshInstance3D).mesh:
		out = cur * (node as MeshInstance3D).mesh.get_aabb()
		has = true
	for ch in node.get_children():
		var ca := _calc_aabb(ch, cur)
		if ca.size.length_squared() > 0.00001:
			out = ca if not has else out.merge(ca)
			has = true
	return out


static func _add_box(st: SurfaceTool, c: Vector3, sz: Vector3) -> void:
	var h := sz * 0.5
	_q(st, c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(h.x, h.y, h.z), Vector3.RIGHT)
	_q(st, c + Vector3(-h.x, -h.y, -h.z), c + Vector3(-h.x, -h.y, h.z), c + Vector3(-h.x, h.y, h.z), c + Vector3(-h.x, h.y, -h.z), Vector3.LEFT)
	_q(st, c + Vector3(-h.x, h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z), Vector3.UP)
	_q(st, c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(-h.x, -h.y, h.z), Vector3.DOWN)
	_q(st, c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z), Vector3.BACK)
	_q(st, c + Vector3(h.x, -h.y, -h.z), c + Vector3(-h.x, -h.y, -h.z), c + Vector3(-h.x, h.y, -h.z), c + Vector3(h.x, h.y, -h.z), Vector3.FORWARD)


static func _q(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3) -> void:
	if (p1 - p0).cross(p2 - p0).dot(n) >= 0.0:
		st.set_normal(n); st.add_vertex(p0)
		st.set_normal(n); st.add_vertex(p2)
		st.set_normal(n); st.add_vertex(p1)
		st.set_normal(n); st.add_vertex(p0)
		st.set_normal(n); st.add_vertex(p3)
		st.set_normal(n); st.add_vertex(p2)
	else:
		st.set_normal(n); st.add_vertex(p0)
		st.set_normal(n); st.add_vertex(p1)
		st.set_normal(n); st.add_vertex(p2)
		st.set_normal(n); st.add_vertex(p0)
		st.set_normal(n); st.add_vertex(p2)
		st.set_normal(n); st.add_vertex(p3)


static func _emit_mat(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.roughness = 0.16
	return m


static func _st() -> SurfaceTool:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	return s


static func _commit_mi(st: SurfaceTool, mat: Material, node_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi
