class_name AssetLibrary
extends RefCounted

## Loads and caches Poly Haven CC0 PBR textures and shared materials/shaders.

const TEX_BASE := "res://assets/textures/"

var _tex_cache: Dictionary = {}
var _mat_cache: Dictionary = {}
var _facade_mats: Array[ShaderMaterial] = []

var facade_shader: Shader
var road_shader: Shader
var foliage_shader: Shader
var palm_frond_tex: ImageTexture
var leaf_cluster_tex: ImageTexture
var contact_shadow_tex: ImageTexture
var light_pool_tex: ImageTexture


func _init() -> void:
	facade_shader = load("res://assets/shaders/window_facade.gdshader")
	road_shader = load("res://assets/shaders/road_surface.gdshader")
	foliage_shader = load("res://assets/shaders/foliage_wind.gdshader")
	palm_frond_tex = _build_palm_frond_texture()
	leaf_cluster_tex = _build_leaf_cluster_texture()
	contact_shadow_tex = _build_radial_texture(Color(0, 0, 0, 0.58), 2.0)
	light_pool_tex = _build_radial_texture(Color(1.0, 0.80, 0.42, 0.95), 1.6)


func load_tex(folder: String, map_name: String) -> Texture2D:
	var key := folder + "/" + map_name
	if _tex_cache.has(key):
		return _tex_cache[key]
	for ext in ["jpg", "png"]:
		var path: String = TEX_BASE + folder + "/" + map_name + "." + ext
		if ResourceLoader.exists(path):
			var t := load(path) as Texture2D
			if t:
				_tex_cache[key] = t
				return t
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img and not img.is_empty():
				img.generate_mipmaps()
				var tex := ImageTexture.create_from_image(img)
				_tex_cache[key] = tex
				return tex
	return null


func make_pbr_mat(key: String, folder: String, tint: Color = Color.WHITE, uv_scale: float = 0.25, roughness_mult: float = 1.0, metallic: float = 0.0, use_vertex_color: bool = false) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	var alb := load_tex(folder, "diffuse")
	var nrm := load_tex(folder, "nor_gl")
	var rgh := load_tex(folder, "rough")
	if alb:
		m.albedo_texture = alb
	if nrm:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = 0.9
	if rgh:
		m.roughness_texture = rgh
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness = clampf(roughness_mult, 0.05, 1.0)
	m.metallic = metallic
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.vertex_color_use_as_albedo = use_vertex_color
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mat_cache[key] = m
	return m


func make_simple_mat(key: String, color: Color, roughness: float = 0.65, metallic: float = 0.0, emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	_mat_cache[key] = m
	return m


func make_road_mat(key: String, folder: String, tint: Color, uv_scale: float, dampness: float) -> ShaderMaterial:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var sm := ShaderMaterial.new()
	sm.shader = road_shader
	var alb := load_tex(folder, "diffuse")
	var nrm := load_tex(folder, "nor_gl")
	var rgh := load_tex(folder, "rough")
	if alb:
		sm.set_shader_parameter("road_albedo", alb)
	if nrm:
		sm.set_shader_parameter("road_normal", nrm)
	if rgh:
		sm.set_shader_parameter("road_rough", rgh)
	sm.set_shader_parameter("tint_color", tint)
	sm.set_shader_parameter("uv_scale", uv_scale)
	sm.set_shader_parameter("dampness", dampness)
	_mat_cache[key] = sm
	return sm


func make_facade_mat(folder: String, wall_tint: Color, trim_color: Color, grid: Vector2, win_size: Vector2, lit_prob: float, seed_val: float, wall_uv_scale: float = 0.25) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = facade_shader
	var alb := load_tex(folder, "diffuse")
	var nrm := load_tex(folder, "nor_gl")
	var rgh := load_tex(folder, "rough")
	if alb:
		sm.set_shader_parameter("wall_albedo", alb)
	if nrm:
		sm.set_shader_parameter("wall_normal", nrm)
	if rgh:
		sm.set_shader_parameter("wall_rough", rgh)
	sm.set_shader_parameter("wall_tint", wall_tint)
	sm.set_shader_parameter("trim_color", trim_color)
	sm.set_shader_parameter("window_grid", grid)
	sm.set_shader_parameter("window_size", win_size)
	sm.set_shader_parameter("wall_uv_scale", wall_uv_scale)
	sm.set_shader_parameter("lit_probability", lit_prob)
	sm.set_shader_parameter("night_emission", 0.0)
	sm.set_shader_parameter("building_seed", seed_val)
	_facade_mats.append(sm)
	return sm


func set_night_emission(level: float) -> void:
	for sm in _facade_mats:
		sm.set_shader_parameter("night_emission", level)


func make_foliage_mat(key: String, base_col: Color, tip_col: Color, is_palm: bool) -> ShaderMaterial:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var sm := ShaderMaterial.new()
	sm.shader = foliage_shader
	sm.set_shader_parameter("leaf_color", base_col)
	sm.set_shader_parameter("leaf_tip_color", tip_col)
	sm.set_shader_parameter("use_alpha_mask", true)
	sm.set_shader_parameter("sway_amount", 0.14 if is_palm else 0.06)
	sm.set_shader_parameter("leaf_mask", palm_frond_tex if is_palm else leaf_cluster_tex)
	_mat_cache[key] = sm
	return sm


func make_contact_shadow_mat() -> StandardMaterial3D:
	if _mat_cache.has("contact_shadow"):
		return _mat_cache["contact_shadow"]
	var m := StandardMaterial3D.new()
	m.albedo_texture = contact_shadow_tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = 1
	_mat_cache["contact_shadow"] = m
	return m


func make_light_pool_mat() -> StandardMaterial3D:
	if _mat_cache.has("light_pool"):
		return _mat_cache["light_pool"]
	var m := StandardMaterial3D.new()
	m.albedo_texture = light_pool_tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.albedo_color = Color(1.0, 0.85, 0.55, 0.0)
	m.render_priority = 2
	_mat_cache["light_pool"] = m
	return m


func _build_radial_texture(color: Color, falloff: float) -> ImageTexture:
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center := Vector2(sz - 1, sz - 1) * 0.5
	var max_r := float(sz) * 0.5
	for y in sz:
		for x in sz:
			var d := Vector2(x, y).distance_to(center) / max_r
			var a := pow(clampf(1.0 - d, 0.0, 1.0), falloff) * color.a
			img.set_pixel(x, y, Color(color.r, color.g, color.b, a))
	return ImageTexture.create_from_image(img)


func _build_palm_frond_texture() -> ImageTexture:
	# Alpha-masked pinnate palm leaf texture (spine + angled leaflets)
	var w := 64
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		var v := float(y) / float(h - 1)  # 0 at base, 1 at tip
		var env := sin(clampf(v, 0.0, 1.0) * PI) * 0.95
		if v < 0.08:
			env *= v / 0.08
		for x in w:
			var u := (float(x) / float(w - 1)) * 2.0 - 1.0  # -1..1
			var au := absf(u)
			if au < 0.055:
				img.set_pixel(x, y, Color(1, 1, 1, 1))
			elif au < env:
				# Angled leaflet stripes sweeping toward tip
				var stripe := sin((v * 26.0 - au * 7.5) * PI)
				if stripe > -0.25:
					img.set_pixel(x, y, Color(1, 1, 1, 1))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _build_leaf_cluster_texture() -> ImageTexture:
	# Realistic alpha-cutout broadleaf foliage spray (overlapping oval leaves on organic stems)
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 99441
	var center := Vector2(64, 64)
	for i in 48:
		var ang := rng.randf() * TAU
		var dist := sqrt(rng.randf()) * 44.0
		var lc := center + Vector2(cos(ang), sin(ang)) * dist
		var la := ang + rng.randf_range(-0.6, 0.6)
		var ca := cos(la); var sa := sin(la)
		var rx := rng.randf_range(10.0, 18.0)
		var ry := rng.randf_range(5.5, 9.5)
		var shade := rng.randf_range(0.62, 1.0)
		for y in range(maxi(0, int(lc.y - 20)), mini(sz, int(lc.y + 20))):
			for x in range(maxi(0, int(lc.x - 20)), mini(sz, int(lc.x + 20))):
				var d := Vector2(x, y) - lc
				var lx := d.x * ca + d.y * sa
				var ly := -d.x * sa + d.y * ca
				var e := (lx * lx) / (rx * rx) + (ly * ly) / (ry * ry)
				if e <= 1.0:
					img.set_pixel(x, y, Color(shade, shade, shade, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
