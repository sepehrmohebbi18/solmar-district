extends Node

## Autoload singleton storing live game state, HUD bindings, and test hooks.

signal state_changed
signal notification_posted(text: String)

var player: Node3D = null
var active_car: RigidBody3D = null
var cars: Array[RigidBody3D] = []
var day_night: Node = null
var traffic_system: Node = null
var police_system: Node = null
var audio: Node = null

var health: float = 100.0
var max_health: float = 100.0
var money: int = 250
var wanted_stars: int = 0
var wanted_timer: float = 0.0

var fps_smooth: float = 60.0
var collision_count: int = 0
var error_notes: Array[String] = []

# Mission & pickup state
var mission_active: bool = false
var mission_text: String = ""
var mission_timer: float = 0.0
var mission_checkpoint: Vector3 = Vector3.ZERO

# Touch input state shared between HUD virtual controls and player/car controllers
var touch_move: Vector2 = Vector2.ZERO          # x=strafe/steer, y=-forward/throttle
var touch_look_delta: Vector2 = Vector2.ZERO
var touch_sprint: bool = false
var touch_jump_pressed: bool = false
var touch_interact_pressed: bool = false
var touch_handbrake: bool = false
var touch_gas: bool = false
var touch_brake: bool = false
var touch_steer: float = 0.0
var is_touch_mode: bool = false

# Minimap live draw data
var parked_positions: Array[Vector3] = []
var traffic_positions: Array[Vector3] = []
var ped_positions: Array[Vector3] = []
var police_positions: Array[Vector3] = []
var pickup_positions: Array[Vector3] = []


func _ready() -> void:
	is_touch_mode = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func _process(delta: float) -> void:
	var inst_fps := Engine.get_frames_per_second()
	fps_smooth = lerpf(fps_smooth, float(inst_fps), clampf(delta * 2.0, 0.0, 1.0))

	if wanted_stars > 0:
		wanted_timer -= delta
		if wanted_timer <= 0.0:
			wanted_stars = maxi(0, wanted_stars - 1)
			wanted_timer = 18.0
			state_changed.emit()


func register_player(p: Node3D) -> void:
	player = p


func register_car(c: RigidBody3D) -> void:
	if not cars.has(c):
		cars.append(c)


func set_active_car(c: RigidBody3D) -> void:
	active_car = c
	state_changed.emit()


func add_money(amount: int) -> void:
	money = maxi(0, money + amount)
	state_changed.emit()


func damage_player(amount: float) -> void:
	health = clampf(health - amount, 0.0, max_health)
	if health <= 0.0:
		health = max_health
		notification_posted.emit("Respawned at Central Park")
		if player and is_instance_valid(player):
			player.global_position = CityLayout.get_player_spawn()
	state_changed.emit()


func register_collision(severity: float) -> void:
	collision_count += 1
	if severity > 0.35:
		add_wanted_heat(severity)


func add_wanted_heat(severity: float) -> void:
	if severity > 0.55 and wanted_stars < 3:
		trigger_crime(1)
	elif wanted_stars > 0:
		wanted_timer = maxf(wanted_timer, 18.0)


func trigger_crime(stars_delta: int = 1) -> void:
	wanted_stars = clampi(wanted_stars + stars_delta, 0, 5)
	wanted_timer = 22.0
	state_changed.emit()


func consume_jump() -> bool:
	if touch_jump_pressed:
		touch_jump_pressed = false
		return true
	return false


func consume_interact() -> bool:
	if touch_interact_pressed:
		touch_interact_pressed = false
		return true
	return false


func consume_look_delta() -> Vector2:
	var d := touch_look_delta
	touch_look_delta = Vector2.ZERO
	return d


func get_player_focus_pos() -> Vector3:
	if active_car and is_instance_valid(active_car):
		return active_car.global_position
	if player and is_instance_valid(player):
		return player.global_position
	return Vector3.ZERO


func get_player_focus_yaw() -> float:
	if active_car and is_instance_valid(active_car):
		return active_car.rotation.y
	if player and is_instance_valid(player):
		return player.rotation.y
	return 0.0
