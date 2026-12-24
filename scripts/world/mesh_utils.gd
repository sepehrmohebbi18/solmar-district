class_name MeshUtils
extends RefCounted

## Fast procedural ArrayMesh helpers with clean normals, UVs, and vertex AO.


static func add_box(st: SurfaceTool, center: Vector3, size: Vector3, col_bottom: Color = Color.WHITE, col_top: Color = Color.WHITE, uv_scale: float = 0.25) -> void:
	var h := size * 0.5
	var c := center
	# 6 faces: +X, -X, +Y, -Y, +Z, -Z
	_add_quad(st,
		c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, -h.y, -h.z),
		c + Vector3(h.x, h.y, -h.z), c + Vector3(h.x, h.y, h.z),
		Vector3.RIGHT, col_bottom, col_top, size.z * uv_scale, size.y * uv_scale)
	_add_quad(st,
		c + Vector3(-h.x, -h.y, -h.z), c + Vector3(-h.x, -h.y, h.z),
		c + Vector3(-h.x, h.y, h.z), c + Vector3(-h.x, h.y, -h.z),
		Vector3.LEFT, col_bottom, col_top, size.z * uv_scale, size.y * uv_scale)
	_add_quad(st,
		c + Vector3(-h.x, h.y, h.z), c + Vector3(h.x, h.y, h.z),
		c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z),
		Vector3.UP, col_top, col_top, size.x * uv_scale, size.z * uv_scale)
	_add_quad(st,
		c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z),
		c + Vector3(h.x, -h.y, h.z), c + Vector3(-h.x, -h.y, h.z),
		Vector3.DOWN, col_bottom, col_bottom, size.x * uv_scale, size.z * uv_scale)
	_add_quad(st,
		c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z),
		c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z),
		Vector3.BACK, col_bottom, col_top, size.x * uv_scale, size.y * uv_scale)
	_add_quad(st,
		c + Vector3(h.x, -h.y, -h.z), c + Vector3(-h.x, -h.y, -h.z),
		c + Vector3(-h.x, h.y, -h.z), c + Vector3(h.x, h.y, -h.z),
		Vector3.FORWARD, col_bottom, col_top, size.x * uv_scale, size.y * uv_scale)


static func add_box_xform(st: SurfaceTool, xf: Transform3D, size: Vector3, col_bottom: Color = Color.WHITE, col_top: Color = Color.WHITE, uv_scale: float = 0.25) -> void:
	var h := size * 0.5
	var n := xf.basis
	_add_quad(st,
		xf * Vector3(h.x, -h.y, h.z), xf * Vector3(h.x, -h.y, -h.z),
		xf * Vector3(h.x, h.y, -h.z), xf * Vector3(h.x, h.y, h.z),
		(n * Vector3.RIGHT).normalized(), col_bottom, col_top, size.z * uv_scale, size.y * uv_scale)
	_add_quad(st,
		xf * Vector3(-h.x, -h.y, -h.z), xf * Vector3(-h.x, -h.y, h.z),
		xf * Vector3(-h.x, h.y, h.z), xf * Vector3(-h.x, h.y, -h.z),
		(n * Vector3.LEFT).normalized(), col_bottom, col_top, size.z * uv_scale, size.y * uv_scale)
	_add_quad(st,
		xf * Vector3(-h.x, h.y, h.z), xf * Vector3(h.x, h.y, h.z),
		xf * Vector3(h.x, h.y, -h.z), xf * Vector3(-h.x, h.y, -h.z),
		(n * Vector3.UP).normalized(), col_top, col_top, size.x * uv_scale, size.z * uv_scale)
	_add_quad(st,
		xf * Vector3(-h.x, -h.y, -h.z), xf * Vector3(h.x, -h.y, -h.z),
		xf * Vector3(h.x, -h.y, h.z), xf * Vector3(-h.x, -h.y, h.z),
		(n * Vector3.DOWN).normalized(), col_bottom, col_bottom, size.x * uv_scale, size.z * uv_scale)
	_add_quad(st,
		xf * Vector3(-h.x, -h.y, h.z), xf * Vector3(h.x, -h.y, h.z),
		xf * Vector3(h.x, h.y, h.z), xf * Vector3(-h.x, h.y, h.z),
		(n * Vector3.BACK).normalized(), col_bottom, col_top, size.x * uv_scale, size.y * uv_scale)
	_add_quad(st,
		xf * Vector3(h.x, -h.y, -h.z), xf * Vector3(-h.x, -h.y, -h.z),
		xf * Vector3(-h.x, h.y, -h.z), xf * Vector3(h.x, h.y, -h.z),
		(n * Vector3.FORWARD).normalized(), col_bottom, col_top, size.x * uv_scale, size.y * uv_scale)


static func add_flat_quad(st: SurfaceTool, center: Vector3, size_x: float, size_z: float, col: Color = Color.WHITE, uv_scale: float = 0.25) -> void:
	var hx := size_x * 0.5
	var hz := size_z * 0.5
	_add_quad(st,
		center + Vector3(-hx, 0, hz), center + Vector3(hx, 0, hz),
		center + Vector3(hx, 0, -hz), center + Vector3(-hx, 0, -hz),
		Vector3.UP, col, col, size_x * uv_scale, size_z * uv_scale)


static func add_cylinder(st: SurfaceTool, base: Vector3, r_bot: float, r_top: float, height: float, segs: int = 10, col_bot: Color = Color.WHITE, col_top: Color = Color.WHITE, cap_top: bool = true) -> void:
	var step := TAU / float(segs)
	var top_y := base.y + height
	for i in segs:
		var a0 := float(i) * step
		var a1 := float(i + 1) * step
		var c0 := cos(a0)
		var s0 := sin(a0)
		var c1 := cos(a1)
		var s1 := sin(a1)
		var p0 := Vector3(base.x + c0 * r_bot, base.y, base.z + s0 * r_bot)
		var p1 := Vector3(base.x + c1 * r_bot, base.y, base.z + s1 * r_bot)
		var p2 := Vector3(base.x + c1 * r_top, top_y, base.z + s1 * r_top)
		var p3 := Vector3(base.x + c0 * r_top, top_y, base.z + s0 * r_top)
		var n0 := Vector3(c0, 0.0, s0)
		var n1 := Vector3(c1, 0.0, s1)
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		# Winding order: outward facing CW (Godot 4 front-face convention)
		st.set_color(col_bot); st.set_normal(n0); st.set_uv(Vector2(u0, 0)); st.add_vertex(p0)
		st.set_color(col_top); st.set_normal(n1); st.set_uv(Vector2(u1, 1)); st.add_vertex(p2)
		st.set_color(col_top); st.set_normal(n0); st.set_uv(Vector2(u0, 1)); st.add_vertex(p3)

		st.set_color(col_bot); st.set_normal(n0); st.set_uv(Vector2(u0, 0)); st.add_vertex(p0)
		st.set_color(col_bot); st.set_normal(n1); st.set_uv(Vector2(u1, 0)); st.add_vertex(p1)
		st.set_color(col_top); st.set_normal(n1); st.set_uv(Vector2(u1, 1)); st.add_vertex(p2)

		if cap_top and r_top > 0.001:
			st.set_color(col_top); st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(Vector3(base.x, top_y, base.z))
			st.set_color(col_top); st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5 + c0 * 0.5, 0.5 + s0 * 0.5)); st.add_vertex(p3)
			st.set_color(col_top); st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5 + c1 * 0.5, 0.5 + s1 * 0.5)); st.add_vertex(p2)


static func add_tube_segment(st: SurfaceTool, p_bot: Vector3, p_top: Vector3, r_bot: float, r_top: float, segs: int = 8, col_bot: Color = Color.WHITE, col_top: Color = Color.WHITE, v0: float = 0.0, v1: float = 1.0) -> void:
	# Seamless angled tube ring connecting p_bot -> p_top (for curved palm trunks with zero gaps!)
	var axis := (p_top - p_bot).normalized()
	var up_ref := Vector3.FORWARD if absf(axis.dot(Vector3.UP)) > 0.95 else Vector3.UP
	var tan_x := axis.cross(up_ref).normalized()
	var tan_z := axis.cross(tan_x).normalized()
	var step := TAU / float(segs)
	for i in segs:
		var a0 := float(i) * step
		var a1 := float(i + 1) * step
		var n0 := tan_x * cos(a0) + tan_z * sin(a0)
		var n1 := tan_x * cos(a1) + tan_z * sin(a1)
		var v00 := p_bot + n0 * r_bot
		var v10 := p_bot + n1 * r_bot
		var v11 := p_top + n1 * r_top
		var v01 := p_top + n0 * r_top
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		# Winding order verified with normal dot
		var tri_n := (v11 - v00).cross(v01 - v00)
		if tri_n.dot(n0) >= 0.0:
			st.set_color(col_bot); st.set_normal(n0); st.set_uv(Vector2(u0, v0)); st.add_vertex(v00)
			st.set_color(col_top); st.set_normal(n1); st.set_uv(Vector2(u1, v1)); st.add_vertex(v11)
			st.set_color(col_top); st.set_normal(n0); st.set_uv(Vector2(u0, v1)); st.add_vertex(v01)
			st.set_color(col_bot); st.set_normal(n0); st.set_uv(Vector2(u0, v0)); st.add_vertex(v00)
			st.set_color(col_bot); st.set_normal(n1); st.set_uv(Vector2(u1, v0)); st.add_vertex(v10)
			st.set_color(col_top); st.set_normal(n1); st.set_uv(Vector2(u1, v1)); st.add_vertex(v11)
		else:
			st.set_color(col_bot); st.set_normal(n0); st.set_uv(Vector2(u0, v0)); st.add_vertex(v00)
			st.set_color(col_top); st.set_normal(n0); st.set_uv(Vector2(u0, v1)); st.add_vertex(v01)
			st.set_color(col_top); st.set_normal(n1); st.set_uv(Vector2(u1, v1)); st.add_vertex(v11)
			st.set_color(col_bot); st.set_normal(n0); st.set_uv(Vector2(u0, v0)); st.add_vertex(v00)
			st.set_color(col_top); st.set_normal(n1); st.set_uv(Vector2(u1, v1)); st.add_vertex(v11)
			st.set_color(col_bot); st.set_normal(n1); st.set_uv(Vector2(u1, v0)); st.add_vertex(v10)


static func add_icosphere_blob(st: SurfaceTool, center: Vector3, radius: Vector3, rings: int = 5, segs: int = 8, ao_min: float = 0.55) -> void:
	for r in rings:
		var v0 := float(r) / float(rings)
		var v1 := float(r + 1) / float(rings)
		var phi0 := v0 * PI
		var phi1 := v1 * PI
		for s in segs:
			var u0 := float(s) / float(segs)
			var u1 := float(s + 1) / float(segs)
			var th0 := u0 * TAU
			var th1 := u1 * TAU
			var p00 := _ellipsoid_pt(center, radius, phi0, th0)
			var p10 := _ellipsoid_pt(center, radius, phi1, th0)
			var p11 := _ellipsoid_pt(center, radius, phi1, th1)
			var p01 := _ellipsoid_pt(center, radius, phi0, th1)
			var n00 := (p00 - center).normalized()
			var n10 := (p10 - center).normalized()
			var n11 := (p11 - center).normalized()
			var n01 := (p01 - center).normalized()
			var c00 := _leaf_col(v0, ao_min)
			var c10 := _leaf_col(v1, ao_min)
			# Godot front-face CW convention
			st.set_color(c00); st.set_normal(n00); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_color(c10); st.set_normal(n11); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_color(c00); st.set_normal(n01); st.set_uv(Vector2(u1, v0)); st.add_vertex(p01)

			st.set_color(c00); st.set_normal(n00); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_color(c10); st.set_normal(n10); st.set_uv(Vector2(u0, v1)); st.add_vertex(p10)
			st.set_color(c10); st.set_normal(n11); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)


static func _ellipsoid_pt(c: Vector3, r: Vector3, phi: float, th: float) -> Vector3:
	var sp := sin(phi)
	# Subtle organic bumpiness so trees read as leafy tufts rather than smooth balloons
	var lump := 1.0 + 0.14 * sin(phi * 5.0 + th * 3.0) * cos(th * 4.0 - phi * 2.0)
	return c + Vector3(sp * cos(th) * r.x * lump, cos(phi) * r.y * lump, sp * sin(th) * r.z * lump)


static func _leaf_col(v_from_top: float, ao_min: float) -> Color:
	var height_f := 1.0 - v_from_top  # 1 at top, 0 at bottom
	var ao := lerpf(ao_min, 1.0, height_f)
	return Color(ao, height_f, 0.0, 1.0)


static func _add_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, c_bot: Color, c_top: Color, uv_w: float, uv_h: float) -> void:
	# Note: Godot uses CW front-face culling when viewed from outside (+n).
	# Given p0=BL, p1=BR, p2=TR, p3=TL in viewer space facing +n:
	# (p1-p0)x(p2-p0) points toward +n (CCW in OpenGL); Godot front-face is CW -> pass p0, p2, p1 and p0, p3, p2!
	st.set_color(c_bot); st.set_normal(n); st.set_uv(Vector2(0, uv_h)); st.add_vertex(p0)
	st.set_color(c_top); st.set_normal(n); st.set_uv(Vector2(uv_w, 0)); st.add_vertex(p2)
	st.set_color(c_bot); st.set_normal(n); st.set_uv(Vector2(uv_w, uv_h)); st.add_vertex(p1)

	st.set_color(c_bot); st.set_normal(n); st.set_uv(Vector2(0, uv_h)); st.add_vertex(p0)
	st.set_color(c_top); st.set_normal(n); st.set_uv(Vector2(0, 0)); st.add_vertex(p3)
	st.set_color(c_top); st.set_normal(n); st.set_uv(Vector2(uv_w, 0)); st.add_vertex(p2)


static func make_mesh_instance(st: SurfaceTool, mat: Material, mesh_name: String = "Mesh", cast_shadow: bool = true) -> MeshInstance3D:
	# Generate clean tangents so PBR normal maps never produce speckled artifacts on GL Compatibility
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func start_st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func add_collider_box(parent: Node3D, center: Vector3, size: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = center
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


static func add_contact_shadow(parent: Node3D, pos: Vector3, sx: float, sz: float, mat: Material) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(sx, sz)
	q.orientation = PlaneMesh.FACE_Y
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.position = pos + Vector3(0, 0.025, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
