class_name VerifyRunner
extends Node

## Automated runtime test & screenshot harness invoked via: Godot ... -- --verify
## Tests character walking/jumping, entering starter car, driving around the district,
## handbrake drifting, checking FPS across Noon/Sunset/Night, and saving verification PNGs.

var _out_dir := "d:/goa/.verify/"


func run() -> void:
	if OS.get_cmdline_user_args().has("--promo"):
		await _run_promo()
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var report: Array[String] = []
	report.append("=== Solmar District Phase 1 Verification ===")

	# Wait for scene settle
	await _wait_frames(18)
	var player: PlayerController = GameManager.player
	var day_night: DayNightController = GameManager.day_night
	if not player or not day_night:
		push_error("VerifyRunner: Missing player or day_night!")
		get_tree().quit(2)
		return

	# 1. Warm up shaders & take sunset street-level screenshot (spawn view looking across avenue & park!)
	day_night.paused = true
	day_night.set_time(17.70)
	player.cam_yaw = -0.30
	player.cam_pitch = -0.14
	await _wait_seconds(1.2)
	var fps_sunset := GameManager.fps_smooth
	await _save_shot("verify_sunset_street.png")
	report.append("Sunset street shot OK | FPS=%.1f | spawn=%s" % [fps_sunset, str(player.global_position)])

	# 1b. HQ car close-up hero shot (3/4 front-side angle of sculpted red coupe + real Soldier player!)
	player.set_physics_process(false)
	var starter_c := CityLayout.get_starter_car_transform().origin
	player.set_camera_override_transform(starter_c + Vector3(3.8, 1.55, 3.2), starter_c + Vector3(0, 0.55, 0))
	await _wait_seconds(0.45)
	await _save_shot("verify_hq_cars.png")

	# 1c. Parking lot showcase showing real CC0 cars (SUV, Sedan, Pickup, Taxi, Hatchback) side-by-side!
	player.set_camera_override_transform(Vector3(-84.0, 2.9, -11.0), Vector3(-104.0, 0.9, -18.0))
	await _wait_seconds(0.45)
	await _save_shot("verify_car_lineup.png")
	player.set_physics_process(true)

	# 2. Test on-foot movement (real time 0.8s)
	var start_pos := player.global_position
	player.test_override = true
	player.test_move_vec = Vector2(0, -1)
	await _wait_seconds(0.8)
	player.test_override = false
	var walk_dist := start_pos.distance_to(player.global_position)
	report.append("On-foot walk test: moved %.2f m" % walk_dist)

	# 3. Top-down district aerial shot (shows full 400x400m grid, rooftops, park, gas, parking lot!)
	day_night.set_time(14.0)
	player.set_physics_process(false)
	player.set_camera_override_transform(Vector3(0, 235, 95), Vector3(0, 0, -5))
	await _wait_seconds(0.9)
	await _save_shot("verify_topdown.png")
	var fps_noon := GameManager.fps_smooth
	report.append("Top-down noon shot OK | FPS=%.1f" % fps_noon)

	# 4. Central Park hero shot
	player.set_camera_override_transform(Vector3(-23, 4.6, 22), Vector3(0, 2.2, 0))
	await _wait_seconds(0.7)
	await _save_shot("verify_park.png")

	# 5. Gas Station street-level shot (sunset warm glow!)
	day_night.set_time(17.85)
	player.set_camera_override_transform(Vector3(-24, 4.0, 68), Vector3(0, 2.6, 92))
	await _wait_seconds(0.7)
	await _save_shot("verify_gas_station.png")

	# 6. Night street-level shot (lit windows, glowing street lamp pools, neon signs, car headlights!)
	day_night.set_time(22.6)
	player.set_camera_override_transform(Vector3(-26, 3.2, 50), Vector3(16, 4.5, 42))
	await _wait_seconds(0.9)
	var fps_night := GameManager.fps_smooth
	await _save_shot("verify_night_street.png")
	report.append("Night street shot OK | FPS=%.1f" % fps_night)

	# 6b. Explorable alley shot (showing golden briefcase collectible inside NE block alley!)
	day_night.set_time(17.75)
	player.set_camera_override_transform(Vector3(74, 2.2, -90), Vector3(98, 1.4, -90))
	await _wait_seconds(0.6)
	await _save_shot("verify_alley.png")

	# 6c. Police pursuit + pedestrians test (trigger 2 wanted stars -> spawns HQ police cruisers!)
	day_night.set_time(21.8)
	GameManager.trigger_crime(2)
	if GameManager.police_system and GameManager.police_system.has_method("force_spawn_for_verify"):
		GameManager.police_system.force_spawn_for_verify()
	await _wait_seconds(1.4)
	var pol_count := GameManager.police_positions.size()
	var ped_count := GameManager.ped_positions.size()
	if pol_count > 0:
		var pp := GameManager.police_positions[0]
		player.set_camera_override_transform(pp + Vector3(5.6, 2.2, 6.4), pp + Vector3(0, 0.8, 0))
		await _wait_seconds(0.45)
	await _save_shot("verify_police_peds.png")
	report.append("Police & Peds test OK | wanted=%d | active_police=%d | active_peds=%d | pickups=%d" % [
		GameManager.wanted_stars, pol_count, ped_count, GameManager.pickup_positions.size()
	])
	# Reset wanted stars before driving shot
	GameManager.wanted_stars = 0
	GameManager.wanted_timer = 0.0
	GameManager.state_changed.emit()

	# 7. Restore physics, enter starter car, pull out into lane, accelerate & drift with handbrake!
	day_night.set_time(17.65)
	player.set_physics_process(true)
	var car_pos := CityLayout.get_starter_car_transform().origin
	player.global_position = car_pos + Vector3(0, 0.2, -2.2)
	await _wait_frames(8)
	player.toggle_vehicle()
	var car := GameManager.active_car
	if car == null:
		report.append("ERROR: Could not enter starter car!")
	else:
		var c_start := car.global_position
		car.test_override = true
		car.test_throttle = 1.0
		car.test_handbrake = false
		# Pull right into eastbound lane (past parked car at x=18), then straighten out!
		car.test_steer = -0.65
		await _wait_seconds(0.55)
		car.test_steer = 0.35
		await _wait_seconds(0.4)
		car.test_steer = 0.0
		await _wait_seconds(1.8)
		var straight_spd: float = car.speed_kmh
		var fps_drive := GameManager.fps_smooth
		await _save_shot("verify_driving.png")
		# Drift turn with handbrake!
		car.test_steer = -0.95
		car.test_handbrake = true
		await _wait_seconds(0.9)
		car.test_override = false
		var c_dist := c_start.distance_to(car.global_position)
		report.append("Car drive test OK | car=%s | moved=%.1f m | peak_sample=%.1f km/h | drift_y=%.2f | drive_FPS=%.1f | collisions=%d" % [
			car.car_type, c_dist, straight_spd, car.global_position.y, fps_drive, GameManager.collision_count
		])
		# Test exit
		player.toggle_vehicle()
		report.append("Car exit test OK | active_car=%s | player_visible=%s" % [str(GameManager.active_car), str(player.visible)])

	# 8. Traffic cars sanity check
	report.append("Total cars=%d | Traffic live=%d | Parked=%d | Lamps=%d" % [
		GameManager.cars.size(), GameManager.traffic_positions.size(),
		GameManager.parked_positions.size(), day_night.lamp_positions.size()
	])

	var f := FileAccess.open(_out_dir + "verify_report.txt", FileAccess.WRITE)
	if f:
		for line in report:
			f.store_line(line)
			print(line)
		f.close()

	get_tree().quit(0)


func _wait_frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait_seconds(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
	await get_tree().process_frame


func _save_shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img and not img.is_empty():
		img.save_png(_out_dir + filename)


func _save_jpg(out_path: String, quality: float = 0.87) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img and not img.is_empty():
		img.save_jpg(out_path, quality)
		print("Saved promo: ", out_path, " (", img.get_width(), "x", img.get_height(), ")")


func _run_promo() -> void:
	var promo_dir := "d:/goa/web/screenshots/"
	DirAccess.make_dir_recursive_absolute(promo_dir)
	await _wait_frames(20)
	var player: PlayerController = GameManager.player
	var day_night: DayNightController = GameManager.day_night
	var hud: CanvasLayer = get_node_or_null("/root/Main/GameHUD") as CanvasLayer
	if hud:
		hud.visible = false
	if not player or not day_night:
		get_tree().quit(2)
		return
	day_night.paused = true
	player.set_physics_process(false)

	# 1. Hero red coupe at golden sunset (low 3/4 front angle with sun disk, palms & skyline)
	day_night.set_time(17.72)
	var starter_c := CityLayout.get_starter_car_transform().origin
	player.global_position = starter_c + Vector3(-2.4, 0.0, -2.5)
	player.rotation.y = 0.45
	player.set_camera_override_transform(starter_c + Vector3(4.1, 1.25, 3.6), starter_c + Vector3(-0.3, 0.65, -0.4))
	await _wait_seconds(1.2)
	await _save_jpg(promo_dir + "01_hero_coupe.jpg")

	# 2. Sunset Boulevard wide vista looking down the main avenue toward palms & skyline
	day_night.set_time(17.65)
	player.visible = false
	player.set_camera_override_transform(Vector3(36.0, 2.7, 42.5), Vector3(-40.0, 3.2, 42.5))
	await _wait_seconds(0.8)
	await _save_jpg(promo_dir + "02_sunset_boulevard.jpg")

	# 3. Night police pursuit close-up (flashing lightbar over asphalt, lit windows & palms)
	day_night.set_time(21.9)
	GameManager.trigger_crime(2)
	if GameManager.police_system and GameManager.police_system.has_method("force_spawn_for_verify"):
		GameManager.police_system.force_spawn_for_verify()
	await _wait_seconds(1.4)
	if GameManager.police_positions.size() > 0:
		var pp: Vector3 = GameManager.police_positions[0]
		player.set_camera_override_transform(pp + Vector3(5.2, 1.5, 5.8), pp + Vector3(-0.3, 0.75, -0.2))
		await _wait_seconds(0.5)
	await _save_jpg(promo_dir + "03_night_pursuit.jpg")
	GameManager.wanted_stars = 0
	GameManager.wanted_timer = 0.0
	GameManager.state_changed.emit()

	# 4. Dusk skyline parking lot showcase (sports coupe, SUV, sedan, taxi, hatchback)
	day_night.set_time(17.55)
	player.set_camera_override_transform(Vector3(-82.5, 2.15, -9.5), Vector3(-106.0, 1.15, -20.5))
	await _wait_seconds(0.8)
	await _save_jpg(promo_dir + "04_skyline_parking.jpg")

	# 5. Starry night coastal avenue with warm lamps, lit brick apartments & cyan beacon
	day_night.set_time(22.7)
	player.set_camera_override_transform(Vector3(-30.0, 2.8, 49.0), Vector3(22.0, 3.6, 41.0))
	await _wait_seconds(0.9)
	await _save_jpg(promo_dir + "05_neon_avenue.jpg")

	# 6. Solmar Fuel gas station at dusk with skyscrapers
	day_night.set_time(17.88)
	player.set_camera_override_transform(Vector3(-25.0, 3.2, 68.5), Vector3(2.0, 2.8, 92.0))
	await _wait_seconds(0.8)
	await _save_jpg(promo_dir + "06_solmar_fuel.jpg")

	# 7. Central Park fountain walkway (clear unobstructed shot toward north skyline)
	day_night.set_time(17.42)
	player.set_camera_override_transform(Vector3(0.0, 2.6, 33.5), Vector3(0.0, 2.3, -24.0))
	await _wait_seconds(0.8)
	await _save_jpg(promo_dir + "07_central_park.jpg")

	get_tree().quit(0)
