class_name GameHUD
extends CanvasLayer

## Sleek mobile/web-friendly HUD:
## - Live minimap with roads, landmarks, traffic, parked cars, and rotating player arrow
## - Health bar, Money counter, Wanted stars, Speedometer (driving), Clock, FPS
## - Interaction prompt ([E] Enter / Exit Vehicle)
## - Virtual touch thumbstick + driving buttons (auto on touch, toggleable with [M])

var _minimap: Control
var _health_bar: ProgressBar
var _money_lbl: Label
var _wanted_lbl: Label
var _clock_lbl: Label
var _fps_lbl: Label
var _speed_panel: PanelContainer
var _speed_lbl: Label
var _prompt_lbl: Label
var _notif_lbl: Label
var _mission_lbl: Label
var _notif_timer: float = 0.0

var _touch_root: Control
var _foot_touch: Control
var _car_touch: Control
var _stick_base: Control
var _stick_knob: Control
var _stick_touch_id: int = -1
var _look_touch_id: int = -1
var _stick_center: Vector2 = Vector2.ZERO
var _force_touch_ui: bool = false


func _ready() -> void:
	_build_ui()
	GameManager.state_changed.connect(_refresh_stats)
	GameManager.notification_posted.connect(_show_notification)
	_refresh_stats()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- TOP-RIGHT: Money, Wanted Stars, Health Bar, Clock, FPS ---
	var tr := VBoxContainer.new()
	tr.anchor_left = 1.0; tr.anchor_right = 1.0; tr.anchor_top = 0.0; tr.anchor_bottom = 0.0
	tr.offset_left = -236; tr.offset_right = -16; tr.offset_top = 16; tr.offset_bottom = 180
	tr.add_theme_constant_override("separation", 5)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tr)

	var top_card := _make_glass_panel()
	tr.add_child(top_card)
	var tbox := VBoxContainer.new()
	tbox.add_theme_constant_override("separation", 4)
	top_card.add_child(tbox)

	var row1 := HBoxContainer.new()
	tbox.add_child(row1)
	_clock_lbl = _make_label("17:36", 14, Color(1.0, 0.90, 0.65))
	row1.add_child(_clock_lbl)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(sp)
	_fps_lbl = _make_label("60 FPS", 12, Color(0.75, 0.90, 0.85))
	row1.add_child(_fps_lbl)

	_money_lbl = _make_label("$250", 24, Color(0.46, 0.92, 0.56))
	_money_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tbox.add_child(_money_lbl)

	_wanted_lbl = _make_label("☆☆☆☆☆", 18, Color(0.85, 0.85, 0.88))
	_wanted_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tbox.add_child(_wanted_lbl)

	_health_bar = ProgressBar.new()
	_health_bar.min_value = 0
	_health_bar.max_value = 100
	_health_bar.value = 100
	_health_bar.custom_minimum_size = Vector2(0, 12)
	_health_bar.show_percentage = false
	var hb_bg := StyleBoxFlat.new()
	hb_bg.bg_color = Color(0.12, 0.14, 0.18, 0.85)
	hb_bg.corner_radius_top_left = 4; hb_bg.corner_radius_top_right = 4
	hb_bg.corner_radius_bottom_left = 4; hb_bg.corner_radius_bottom_right = 4
	var hb_fg := StyleBoxFlat.new()
	hb_fg.bg_color = Color(0.28, 0.82, 0.52)
	hb_fg.corner_radius_top_left = 4; hb_fg.corner_radius_top_right = 4
	hb_fg.corner_radius_bottom_left = 4; hb_fg.corner_radius_bottom_right = 4
	_health_bar.add_theme_stylebox_override("background", hb_bg)
	_health_bar.add_theme_stylebox_override("fill", hb_fg)
	tbox.add_child(_health_bar)

	# --- TOP-LEFT: District title & compact controls hint ---
	var tl := _make_glass_panel()
	tl.position = Vector2(16, 16)
	root.add_child(tl)
	var tl_v := VBoxContainer.new()
	tl_v.add_theme_constant_override("separation", 2)
	tl.add_child(tl_v)
	tl_v.add_child(_make_label("SOLMAR DISTRICT", 16, Color(1.0, 0.84, 0.56)))
	tl_v.add_child(_make_label("WASD Move/Drive • E Car • Space Jump/Drift • T Time • N Mute • M Touch", 11, Color(0.84, 0.87, 0.92, 0.86)))
	_mission_lbl = _make_label("", 12, Color(0.45, 0.94, 1.0))
	tl_v.add_child(_mission_lbl)

	# --- BOTTOM-LEFT: Live Minimap ---
	var map_frame := _make_glass_panel()
	map_frame.anchor_left = 0.0; map_frame.anchor_right = 0.0; map_frame.anchor_top = 1.0; map_frame.anchor_bottom = 1.0
	map_frame.offset_left = 16; map_frame.offset_right = 198; map_frame.offset_top = -198; map_frame.offset_bottom = -16
	root.add_child(map_frame)

	_minimap = MinimapCanvas.new()
	_minimap.custom_minimum_size = Vector2(164, 164)
	_minimap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_minimap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_frame.add_child(_minimap)

	# --- BOTTOM-RIGHT: Speedometer when driving ---
	_speed_panel = _make_glass_panel()
	_speed_panel.anchor_left = 1.0; _speed_panel.anchor_right = 1.0; _speed_panel.anchor_top = 1.0; _speed_panel.anchor_bottom = 1.0
	_speed_panel.offset_left = -150; _speed_panel.offset_right = -16; _speed_panel.offset_top = -92; _speed_panel.offset_bottom = -16
	_speed_panel.visible = false
	root.add_child(_speed_panel)
	_speed_lbl = _make_label("0\nKM/H", 24, Color(1.0, 0.92, 0.72))
	_speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed_panel.add_child(_speed_lbl)

	# --- CENTER-BOTTOM: Interact prompt & transient notifications ---
	_prompt_lbl = _make_label("", 16, Color(1.0, 0.95, 0.75))
	_prompt_lbl.anchor_left = 0.5; _prompt_lbl.anchor_right = 0.5; _prompt_lbl.anchor_top = 1.0; _prompt_lbl.anchor_bottom = 1.0
	_prompt_lbl.offset_left = -180; _prompt_lbl.offset_right = 180; _prompt_lbl.offset_top = -104; _prompt_lbl.offset_bottom = -68
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_prompt_lbl)

	_notif_lbl = _make_label("", 16, Color(1.0, 0.86, 0.52))
	_notif_lbl.anchor_left = 0.5; _notif_lbl.anchor_right = 0.5; _notif_lbl.anchor_top = 0.0; _notif_lbl.anchor_bottom = 0.0
	_notif_lbl.offset_left = -220; _notif_lbl.offset_right = 220; _notif_lbl.offset_top = 74; _notif_lbl.offset_bottom = 104
	_notif_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_notif_lbl)

	# --- TOUCH CONTROLS (mobile/web + [M] toggle) ---
	_build_touch_controls(root)


func _build_touch_controls(root: Control) -> void:
	_touch_root = Control.new()
	_touch_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_root.visible = GameManager.is_touch_mode
	root.add_child(_touch_root)

	# On-foot virtual thumbstick + Jump/Sprint/Enter buttons
	_foot_touch = Control.new()
	_foot_touch.set_anchors_preset(Control.PRESET_FULL_RECT)
	_foot_touch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_root.add_child(_foot_touch)

	_stick_base = Panel.new()
	_stick_base.anchor_left = 0.0; _stick_base.anchor_right = 0.0; _stick_base.anchor_top = 1.0; _stick_base.anchor_bottom = 1.0
	_stick_base.offset_left = 216; _stick_base.offset_right = 342; _stick_base.offset_top = -168; _stick_base.offset_bottom = -42
	var sb_style := StyleBoxFlat.new()
	sb_style.bg_color = Color(0.1, 0.12, 0.16, 0.42)
	sb_style.border_color = Color(1, 1, 1, 0.35)
	sb_style.set_border_width_all(2)
	sb_style.set_corner_radius_all(63)
	_stick_base.add_theme_stylebox_override("panel", sb_style)
	_foot_touch.add_child(_stick_base)

	_stick_knob = Panel.new()
	_stick_knob.position = Vector2(36, 36)
	_stick_knob.size = Vector2(54, 54)
	var sk_style := StyleBoxFlat.new()
	sk_style.bg_color = Color(1, 1, 1, 0.55)
	sk_style.set_corner_radius_all(27)
	_stick_knob.add_theme_stylebox_override("panel", sk_style)
	_stick_base.add_child(_stick_knob)

	_foot_touch.add_child(_make_touch_btn("JUMP", Vector2(-120, -170), Vector2(88, 60), func(down): if down: GameManager.touch_jump_pressed = true))
	_foot_touch.add_child(_make_touch_btn("RUN", Vector2(-220, -170), Vector2(84, 60), func(down): GameManager.touch_sprint = down))
	_foot_touch.add_child(_make_touch_btn("CAR", Vector2(-120, -245), Vector2(88, 60), func(down): if down: GameManager.touch_interact_pressed = true))

	# Driving touch buttons
	_car_touch = Control.new()
	_car_touch.set_anchors_preset(Control.PRESET_FULL_RECT)
	_car_touch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_car_touch.visible = false
	_touch_root.add_child(_car_touch)

	_car_touch.add_child(_make_touch_btn("◀", Vector2(215, -135), Vector2(82, 82), func(down): GameManager.touch_steer = -1.0 if down else (0.0 if GameManager.touch_steer < 0 else GameManager.touch_steer), Control.PRESET_BOTTOM_LEFT))
	_car_touch.add_child(_make_touch_btn("▶", Vector2(308, -135), Vector2(82, 82), func(down): GameManager.touch_steer = 1.0 if down else (0.0 if GameManager.touch_steer > 0 else GameManager.touch_steer), Control.PRESET_BOTTOM_LEFT))
	_car_touch.add_child(_make_touch_btn("GAS", Vector2(-115, -210), Vector2(92, 92), func(down): GameManager.touch_gas = down))
	_car_touch.add_child(_make_touch_btn("BRK", Vector2(-220, -185), Vector2(86, 68), func(down): GameManager.touch_brake = down))
	_car_touch.add_child(_make_touch_btn("DRIFT", Vector2(-220, -265), Vector2(86, 64), func(down): GameManager.touch_handbrake = down))
	_car_touch.add_child(_make_touch_btn("EXIT", Vector2(-115, -310), Vector2(92, 58), func(down): if down: GameManager.touch_interact_pressed = true))


func _make_touch_btn(txt: String, pos: Vector2, sz: Vector2, cb: Callable, anchor: Control.LayoutPreset = Control.PRESET_BOTTOM_RIGHT) -> Button:
	var b := Button.new()
	b.text = txt
	if anchor == Control.PRESET_BOTTOM_LEFT:
		b.anchor_left = 0.0; b.anchor_right = 0.0; b.anchor_top = 1.0; b.anchor_bottom = 1.0
	else:
		b.anchor_left = 1.0; b.anchor_right = 1.0; b.anchor_top = 1.0; b.anchor_bottom = 1.0
	b.offset_left = pos.x; b.offset_right = pos.x + sz.x
	b.offset_top = pos.y; b.offset_bottom = pos.y + sz.y
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.10, 0.14, 0.20, 0.60)
	st.border_color = Color(1, 1, 1, 0.35)
	st.set_border_width_all(1)
	st.set_corner_radius_all(14)
	b.add_theme_stylebox_override("normal", st)
	b.button_down.connect(func(): cb.call(true))
	b.button_up.connect(func(): cb.call(false))
	return b


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		_force_touch_ui = not _force_touch_ui
		_touch_root.visible = _force_touch_ui or GameManager.is_touch_mode

	if not _touch_root.visible:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			var sr := _stick_base.get_global_rect().grow(32.0)
			if _foot_touch.visible and _stick_touch_id == -1 and sr.has_point(st.position):
				_stick_touch_id = st.index
				_stick_center = sr.get_center()
			elif _look_touch_id == -1 and st.position.x > get_viewport().get_visible_rect().size.x * 0.4:
				_look_touch_id = st.index
		else:
			if st.index == _stick_touch_id:
				_stick_touch_id = -1
				GameManager.touch_move = Vector2.ZERO
				_stick_knob.position = Vector2(36, 36)
			elif st.index == _look_touch_id:
				_look_touch_id = -1
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _stick_touch_id:
			var off := (sd.position - _stick_center).limit_length(46.0)
			_stick_knob.position = Vector2(36, 36) + off
			GameManager.touch_move = off / 46.0
		elif sd.index == _look_touch_id:
			GameManager.touch_look_delta += sd.relative


func _process(delta: float) -> void:
	if _minimap:
		_minimap.queue_redraw()
	if GameManager.day_night:
		_clock_lbl.text = GameManager.day_night.get_clock_string()
	_fps_lbl.text = "%d FPS" % int(round(GameManager.fps_smooth))
	if _mission_lbl:
		_mission_lbl.text = GameManager.mission_text
		_mission_lbl.visible = not GameManager.mission_text.is_empty()

	var driving := GameManager.active_car != null and is_instance_valid(GameManager.active_car)
	_speed_panel.visible = driving
	_foot_touch.visible = not driving
	_car_touch.visible = driving
	if driving:
		var spd: float = GameManager.active_car.speed_kmh
		_speed_lbl.text = "%d\nKM/H" % int(round(spd))
		_prompt_lbl.text = "[E] Exit %s" % GameManager.active_car.car_type.capitalize()
	elif GameManager.player and is_instance_valid(GameManager.player) and GameManager.player.nearest_car:
		var nc: CarController = GameManager.player.nearest_car
		_prompt_lbl.text = "[E] Enter %s" % nc.car_type.capitalize()
	else:
		_prompt_lbl.text = ""

	if _notif_timer > 0.0:
		_notif_timer -= delta
		if _notif_timer <= 0.0:
			_notif_lbl.text = ""


func _refresh_stats() -> void:
	_health_bar.value = GameManager.health
	_money_lbl.text = "$%d" % GameManager.money
	var stars := ""
	for i in 5:
		stars += "★" if i < GameManager.wanted_stars else "☆"
	_wanted_lbl.text = stars
	_wanted_lbl.add_theme_color_override("font_color", Color(1.0, 0.80, 0.22) if GameManager.wanted_stars > 0 else Color(0.68, 0.72, 0.78))


func _show_notification(text: String) -> void:
	_notif_lbl.text = text
	_notif_timer = 3.5


func _make_glass_panel() -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.14, 0.68)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.16)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pc


func _make_label(txt: String, fsize: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l


class MinimapCanvas extends Control:
	func _draw() -> void:
		var sz := size
		var c := sz * 0.5
		var view_half := 125.0  # meters radius visible on minimap
		var sc := (minf(sz.x, sz.y) * 0.48) / view_half
		var focus := GameManager.get_player_focus_pos()
		var yaw := GameManager.get_player_focus_yaw()

		# Background
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.10, 0.13, 0.17, 0.94))

		# City blocks (dark slate), Central Park (green), Gas Station (orange), Parking Lot (blue-grey)
		for bx in 3:
			for bz in 3:
				var bcx := CityLayout.BLOCK_CENTERS[bx]
				var bcz := CityLayout.BLOCK_CENTERS[bz]
				var bt := CityLayout.block_type(bx, bz)
				var col := Color(0.22, 0.25, 0.30)
				if bt == "park":
					col = Color(0.22, 0.50, 0.26)
				elif bt == "gas":
					col = Color(0.68, 0.34, 0.18)
				elif bt == "parking":
					col = Color(0.28, 0.35, 0.44)
				var tl := _w2m(Vector2(bcx - 34, bcz - 34), focus, c, sc)
				var rect_sz := Vector2(68, 68) * sc
				draw_rect(Rect2(tl, rect_sz), col)

		# Road grid stripes
		var rw := CityLayout.ROAD_WIDTH * sc
		for r in CityLayout.ROAD_CENTERS:
			var p_h := _w2m(Vector2(-142, r), focus, c, sc)
			draw_rect(Rect2(p_h.x, p_h.y - rw * 0.5, 284 * sc, rw), Color(0.38, 0.41, 0.46))
			var p_v := _w2m(Vector2(r, -142), focus, c, sc)
			draw_rect(Rect2(p_v.x - rw * 0.5, p_v.y, rw, 284 * sc), Color(0.38, 0.41, 0.46))

		# Pedestrians (tiny subtle mint/grey dots)
		for pd in GameManager.ped_positions:
			var mp := _w2m(Vector2(pd.x, pd.z), focus, c, sc)
			if Rect2(Vector2.ZERO, sz).has_point(mp):
				draw_circle(mp, 1.5, Color(0.80, 0.88, 0.84, 0.65))

		# Traffic cars (small cream dots)
		for tp in GameManager.traffic_positions:
			var mp := _w2m(Vector2(tp.x, tp.z), focus, c, sc)
			if Rect2(Vector2.ZERO, sz).has_point(mp):
				draw_circle(mp, 2.4, Color(0.95, 0.88, 0.55))

		# Parked cars (tiny blue dots)
		for pp in GameManager.parked_positions:
			var mp := _w2m(Vector2(pp.x, pp.z), focus, c, sc)
			if Rect2(Vector2.ZERO, sz).has_point(mp):
				draw_circle(mp, 2.0, Color(0.55, 0.78, 0.96))

		# Golden briefcase pickups
		for pk in GameManager.pickup_positions:
			var mp := _w2m(Vector2(pk.x, pk.z), focus, c, sc)
			if Rect2(Vector2.ZERO, sz).has_point(mp):
				draw_circle(mp, 3.0, Color(1.0, 0.82, 0.20))

		# Active Mission Checkpoint / Beacon (cyan ring)
		if GameManager.mission_checkpoint != Vector3.ZERO:
			var mcp := _w2m(Vector2(GameManager.mission_checkpoint.x, GameManager.mission_checkpoint.z), focus, c, sc)
			mcp = Vector2(clampf(mcp.x, 6, sz.x - 6), clampf(mcp.y, 6, sz.y - 6))
			draw_arc(mcp, 4.5, 0, TAU, 16, Color(0.22, 0.94, 1.0), 2.0)

		# Police cruisers (flashing red/blue dots!)
		var police_flip := int(Time.get_ticks_msec() / 160) % 2 == 0
		var pcol := Color(1.0, 0.16, 0.16) if police_flip else Color(0.20, 0.52, 1.0)
		for pol in GameManager.police_positions:
			var mp := _w2m(Vector2(pol.x, pol.z), focus, c, sc)
			if Rect2(Vector2.ZERO, sz).has_point(mp):
				draw_circle(mp, 3.8, pcol)

		# Rotating player arrow at center (forward = -Z)
		var dir2 := Vector2(-sin(yaw), -cos(yaw))
		var right2 := Vector2(dir2.y, -dir2.x)
		var pts := PackedVector2Array([
			c + dir2 * 8.0,
			c - dir2 * 6.0 - right2 * 5.0,
			c - dir2 * 3.0,
			c - dir2 * 6.0 + right2 * 5.0,
		])
		draw_colored_polygon(pts, Color(1.0, 0.96, 0.88))
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.1, 0.1, 0.12), 1.2)

		# Subtle N marker
		draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 1, 1, 0.22), false, 1.5)

	func _w2m(wp: Vector2, focus: Vector3, center: Vector2, sc: float) -> Vector2:
		return center + (wp - Vector2(focus.x, focus.z)) * sc
