class_name DayNightController
extends Node

## Manages continuous day -> golden sunset -> twilight -> night cycle.
## Drives sun light, sky shader, fog, ambient energy, lit windows, street lamps, and headlights.

@export var time_of_day: float = 17.6   # Start at iconic golden sunset! (0..24 hours)
@export var cycle_speed: float = 0.08   # Hours per real second (~5 min full cycle)
@export var paused: bool = false

var sun_light: DirectionalLight3D
var world_env: WorldEnvironment
var sky_mat: ShaderMaterial
var assets: AssetLibrary

var lamp_bulb_mat: StandardMaterial3D
var lamp_pool_mat: StandardMaterial3D
var sign_emit_mats: Array[StandardMaterial3D] = []
var lamp_positions: Array[Vector3] = []
var lamp_omni_pool: Array[OmniLight3D] = []
var vehicle_lights_on: bool = false
var night_factor: float = 0.0

const MAX_POOLED_LAMPS := 6
var _pool_update_timer: float = 0.0


func setup(p_sun: DirectionalLight3D, p_env: WorldEnvironment, p_sky_mat: ShaderMaterial, p_assets: AssetLibrary) -> void:
	sun_light = p_sun
	world_env = p_env
	sky_mat = p_sky_mat
	assets = p_assets
	GameManager.day_night = self

	# Create dynamic OmniLight3D pool for nearest street lamps at night (mobile/web fast!)
	for i in MAX_POOLED_LAMPS:
		var ol := OmniLight3D.new()
		ol.light_color = Color(1.0, 0.78, 0.45)
		ol.light_energy = 0.0
		ol.omni_range = 20.0
		ol.omni_attenuation = 1.4
		ol.shadow_enabled = false
		ol.visible = false
		add_child(ol)
		lamp_omni_pool.append(ol)

	apply_lighting()


func set_time(hour: float) -> void:
	time_of_day = fposmod(hour, 24.0)
	apply_lighting()


func _process(delta: float) -> void:
	if not paused:
		time_of_day = fposmod(time_of_day + cycle_speed * delta, 24.0)
	apply_lighting()

	_pool_update_timer -= delta
	if _pool_update_timer <= 0.0:
		_pool_update_timer = 0.25
		_update_lamp_pool()


func apply_lighting() -> void:
	if not sun_light or not world_env or not sky_mat:
		return

	# Sun angle: 6:00 sunrise (0 deg), 12:00 zenith (90 deg), 18:00 sunset (180 deg)
	var t := (time_of_day - 6.0) / 12.0 * PI
	var elev := sin(t) # -1..1
	var sun_dir := Vector3(cos(t) * 0.85, elev, -0.52).normalized()

	var day_f := clampf(smoothstep(0.08, 0.45, elev), 0.0, 1.0)
	var sunset_f := clampf(1.0 - absf(elev - 0.12) / 0.28, 0.0, 1.0)
	night_factor = clampf(1.0 - smoothstep(-0.22, 0.06, elev), 0.0, 1.0)

	# Direct sun direction points FROM sun toward scene; Light3D looks along -Z
	var active_dir := sun_dir if elev > -0.1 else Vector3(-sun_dir.x, maxf(-sun_dir.y, 0.28), -sun_dir.z).normalized()
	sun_light.basis = Basis.looking_at(-active_dir, Vector3.UP)

	var sun_col_day := Color(1.0, 0.95, 0.86)
	var sun_col_sunset := Color(1.0, 0.54, 0.24)
	var moon_col := Color(0.48, 0.62, 0.95)
	var sun_col := sun_col_sunset.lerp(sun_col_day, day_f).lerp(moon_col, night_factor)
	sun_light.light_color = sun_col
	sun_light.light_energy = lerpf(1.38, 1.42, day_f) * (1.0 - night_factor * 0.72) + night_factor * 0.34
	sun_light.shadow_opacity = lerpf(0.78, 0.45, night_factor)

	# Sky shader uniforms
	sky_mat.set_shader_parameter("sun_dir", sun_dir)
	sky_mat.set_shader_parameter("day_factor", day_f)
	sky_mat.set_shader_parameter("sunset_factor", sunset_f)
	sky_mat.set_shader_parameter("night_factor", night_factor)

	# Environment ambient + sky contribution (Forward+ real sky lighting!)
	var env := world_env.environment
	var amb_day := Color(0.62, 0.76, 0.95)
	var amb_sunset := Color(0.46, 0.40, 0.60)
	var amb_night := Color(0.18, 0.25, 0.44)
	env.ambient_light_color = amb_sunset.lerp(amb_day, day_f).lerp(amb_night, night_factor)
	env.ambient_light_energy = lerpf(0.62, 0.72, day_f) * (1.0 - night_factor * 0.45) + night_factor * 0.22
	env.ambient_light_sky_contribution = lerpf(0.82, 0.92, day_f) * (1.0 - night_factor * 0.75)

	var fog_day := Color(0.66, 0.79, 0.93)
	var fog_sunset := Color(0.84, 0.48, 0.36)
	var fog_night := Color(0.06, 0.08, 0.16)
	env.fog_light_color = fog_sunset.lerp(fog_day, day_f).lerp(fog_night, night_factor)
	env.fog_density = lerpf(0.0014, 0.00055, day_f) + night_factor * 0.00080

	# Street lamps, windows, neon signs, car headlights turn on smoothly after sunset
	var lamp_on := clampf(1.0 - smoothstep(-0.08, 0.14, elev), 0.0, 1.0)
	var win_on := clampf(1.0 - smoothstep(-0.10, 0.08, elev), 0.0, 1.0)
	vehicle_lights_on = lamp_on > 0.22

	if assets:
		assets.set_night_emission(win_on * 1.45)
	if lamp_bulb_mat:
		lamp_bulb_mat.emission_energy_multiplier = lerpf(0.12, 8.5, lamp_on)
	if lamp_pool_mat:
		lamp_pool_mat.albedo_color = Color(1.0, 0.78, 0.40, lamp_on * 0.95)
	for sm in sign_emit_mats:
		sm.emission_energy_multiplier = lerpf(0.18, 0.82, lamp_on)


func _update_lamp_pool() -> void:
	var lamp_on := clampf(night_factor * 1.4 + 0.15, 0.0, 1.0)
	if not vehicle_lights_on or lamp_positions.is_empty():
		for ol in lamp_omni_pool:
			ol.visible = false
		return

	var focus := GameManager.get_player_focus_pos()
	# Find closest MAX_POOLED_LAMPS street lamps
	var indices: Array = []
	for i in lamp_positions.size():
		var d := lamp_positions[i].distance_squared_to(focus)
		if d < 58.0 * 58.0:
			indices.append([d, i])
	indices.sort_custom(func(a, b): return a[0] < b[0])

	for p in lamp_omni_pool.size():
		var ol := lamp_omni_pool[p]
		if p < indices.size():
			var idx: int = indices[p][1]
			ol.position = lamp_positions[idx]
			ol.light_energy = 2.6 * lamp_on
			ol.visible = true
		else:
			ol.visible = false


func get_clock_string() -> String:
	var h := int(floor(time_of_day)) % 24
	var m := int(floor(fmod(time_of_day, 1.0) * 60.0))
	return "%02d:%02d" % [h, m]
