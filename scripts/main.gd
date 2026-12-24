extends Node3D

## Root scene coordinator for Solmar District.
## Assembles Sky, Lighting, City Grid, Detailed Buildings, Landmarks, Props,
## Traffic AI, Parked Cars, Starter Car, Player Character, and HUD.

const CAR_SCENE_PATH := "res://scenes/car_base.tscn"
const PLAYER_SCENE_PATH := "res://scenes/player.tscn"


func _ready() -> void:
	var assets := AssetLibrary.new()

	# 1. Cinematic Forward+ Sky (Real Poly Haven 2K HDRIs if present!) + SSAO + SSR + SSIL + AgX
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://assets/shaders/sky_dynamic.gdshader")
	var hdri_sun_p := "res://assets/hdri/belfast_sunset_puresky_2k.hdr"
	var hdri_day_p := "res://assets/hdri/day_puresky_2k.hdr"
	var h_sun := _load_hdri(hdri_sun_p)
	var h_day := _load_hdri(hdri_day_p)
	if h_sun and h_day:
		sky_mat.set_shader_parameter("hdri_sunset", h_sun)
		sky_mat.set_shader_parameter("hdri_day", h_day)
		sky_mat.set_shader_parameter("use_hdri", true)

	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.72
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# Film-grade AgX tonemapping + grounded urban color grading (kills cartoon oversaturation!)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.96
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.90

	# Real Forward+ depth & bounce realism!
	env.ssao_enabled = true
	env.ssao_radius = 1.8
	env.ssao_intensity = 2.4
	env.ssao_power = 1.4
	env.ssao_detail = 0.65

	env.ssr_enabled = true
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.12
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.25

	env.ssil_enabled = true
	env.ssil_radius = 4.2
	env.ssil_intensity = 0.68

	env.fog_enabled = true
	env.fog_density = 0.0014
	env.fog_sky_affect = 0.28
	env.glow_enabled = true
	env.glow_intensity = 0.28
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.15

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 145.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.15
	sun.directional_shadow_blend_splits = true
	add_child(sun)

	# Local cubemap ReflectionProbe so clearcoat cars & glass reflect actual district buildings!
	var rp := ReflectionProbe.new()
	rp.position = Vector3(0, 12, 45)
	rp.size = Vector3(260, 90, 260)
	rp.update_mode = ReflectionProbe.UPDATE_ONCE
	rp.intensity = 0.85
	rp.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	add_child(rp)

	var day_night := DayNightController.new()
	day_night.name = "DayNightController"
	add_child(day_night)
	day_night.setup(sun, world_env, sky_mat, assets)

	# 2. City Ground, Grid Roads, Sidewalks, Markings
	var city := CityBuilder.new()
	city.name = "CityGrid"
	add_child(city)
	city.build(assets)

	# 3. Buildings & Alleys
	var bldgs := BuildingBuilder.new()
	bldgs.name = "Buildings"
	add_child(bldgs)
	bldgs.build(assets, day_night)

	# 4. Landmarks (Central Park, Gas Station, Parking Lot + Diner)
	var landmarks := LandmarksBuilder.new()
	landmarks.name = "Landmarks"
	add_child(landmarks)
	landmarks.build(assets, day_night)

	# 5. Street Props, Lamps, Traffic Signals, Trees
	var props := PropsBuilder.new()
	props.name = "StreetProps"
	add_child(props)
	props.build(assets, day_night)

	# 6. Spawn Vehicles (Starter Sport Coupe + Curb/Lot Parked Cars)
	var car_scene := load(CAR_SCENE_PATH) as PackedScene
	var vehicles_root := Node3D.new()
	vehicles_root.name = "Vehicles"
	add_child(vehicles_root)

	var starter_car := car_scene.instantiate() as CarController
	starter_car.name = "StarterCoupe"
	starter_car.car_type = "coupe"
	starter_car.paint_color = Color(0.88, 0.22, 0.20)
	vehicles_root.add_child(starter_car)
	# Wait 1 frame before setting transform or spawn right at wheel flush y
	starter_car.global_transform = CityLayout.get_starter_car_transform()

	for i in props.parked_car_spawns.size():
		var sp: Dictionary = props.parked_car_spawns[i]
		var pc := car_scene.instantiate() as CarController
		pc.name = "ParkedCar_%d" % i
		pc.car_type = sp["type"]
		pc.paint_color = sp["color"]
		vehicles_root.add_child(pc)
		pc.global_position = sp["pos"]
		pc.rotation = Vector3(0, sp["yaw"], 0)

	# 7. Synchronized Traffic Lights + AI Lane Cars
	var traffic := TrafficSystem.new()
	traffic.name = "TrafficSystem"
	add_child(traffic)
	traffic.setup(props.intersection_lights, car_scene, vehicles_root)

	# 8. Player Character
	var player_scene := load(PLAYER_SCENE_PATH) as PackedScene
	var player := player_scene.instantiate() as PlayerController
	player.name = "Player"
	add_child(player)
	player.global_position = CityLayout.get_player_spawn()

	# 9. Phase 2 Systems: Audio, Pedestrians, Police AI, Missions & Pickups
	var audio_mgr := AudioManager.new()
	audio_mgr.name = "AudioManager"
	add_child(audio_mgr)

	var peds := PedestrianSystem.new()
	peds.name = "PedestrianSystem"
	add_child(peds)
	peds.setup()

	var police := PoliceSystem.new()
	police.name = "PoliceSystem"
	add_child(police)
	police.setup(car_scene, vehicles_root)

	var missions := MissionSystem.new()
	missions.name = "MissionSystem"
	add_child(missions)
	missions.setup()

	# 10. HUD (Minimap, Stats, Speedo, Mission Banner, Mobile Touch Controls)
	var hud := GameHUD.new()
	hud.name = "GameHUD"
	add_child(hud)

	# Trigger lighting once all lamps & facade shaders are registered
	day_night.apply_lighting()

	# Optional automated verification pass when launched with: -- --verify
	if OS.get_cmdline_user_args().has("--verify"):
		var vr := VerifyRunner.new()
		vr.name = "VerifyRunner"
		add_child(vr)
		vr.run()


func _load_hdri(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null
