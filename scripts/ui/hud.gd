class_name GameHUD
extends CanvasLayer

## Modern coastal-noir HUD (GTA V/VI-inspired layout, original Solmar District identity):
## - Wide clipped bottom-left GPS radar with alleys, landmarks, zone badge, North pill,
##   siren border pulse on wanted, FOV cone, edge-clamped beacons, & integrated HP/car bars
## - Clean box-free top-right telemetry: status pill (clock + FPS), bold cash counter
##   with animated +$ delta popup, and razor-sharp vector 5-point wanted stars (WebGL2-safe!)
## - Minimal top-left brand header, keycap chips & glowing cyan mission tracker
## - Custom arc-gauge speedometer with DRIFT indicator when driving
## - Styled [E] interaction keycap pill, frosted toast notifications, and touch controls

var _map_bezel: PanelContainer
var _map_style: StyleBoxFlat
var _minimap: MinimapCanvas
var _zone_lbl: Label
var _hp_bar: ProgressBar
var _hp_fill_style: StyleBoxFlat
var _hp_val_lbl: Label
var _veh_bar_row: HBoxContainer
var _veh_bar: ProgressBar
var _veh_fill_style: StyleBoxFlat
var _veh_val_lbl: Label

var _stars_ctrl: WantedStarsControl
var _money_lbl: Label
var _money_delta_lbl: Label
var _money_delta_timer: float = 0.0
var _last_money: int = -1
var _clock_lbl: Label
var _fps_lbl: Label

var _mission_pill: PanelContainer
var _mission_dot: ColorRect
var _mission_lbl: Label

var _speed_gauge: SpeedometerGauge
var _prompt_pill: PanelContainer
var _prompt_text_lbl: Label
var _notif_pill: PanelContainer
var _notif_lbl: Label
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
	_last_money = GameManager.money
	_build_ui()
	GameManager.state_changed.connect(_refresh_stats)
	GameManager.notification_posted.connect(_show_notification)
	_refresh_stats()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# =========================================================================
	# TOP-LEFT: Minimal Brand Header + Keycap Strip + Mission Objective Pill
	# =========================================================================
	var tl := VBoxContainer.new()
	tl.position = Vector2(20, 16)
	tl.add_theme_constant_override("separation", 6)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tl)

	var brand_row := HBoxContainer.new()
	brand_row.add_theme_constant_override("separation", 8)
	brand_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_child(brand_row)

	var accent_bar := ColorRect.new()
	accent_bar.color = Color(1.0, 0.72, 0.34)
	accent_bar.custom_minimum_size = Vector2(3, 18)
	accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand_row.add_child(accent_bar)

	var title_lbl := _make_label("SOLMAR DISTRICT", 15, Color(1.0, 0.96, 0.88), 3)
	title_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.70))
	brand_row.add_child(title_lbl)

	# Subtle keycap hint strip (compact, no heavy box over the sky)
	var keys_row := HBoxContainer.new()
	keys_row.add_theme_constant_override("separation", 6)
	keys_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_child(keys_row)
	keys_row.add_child(_make_keycap_hint("WASD", "Move"))
	keys_row.add_child(_make_keycap_hint("E", "Car"))
	keys_row.add_child(_make_keycap_hint("SPACE", "Drift"))
	keys_row.add_child(_make_keycap_hint("T", "Time"))
	keys_row.add_child(_make_keycap_hint("N", "Audio"))
	keys_row.add_child(_make_keycap_hint("M", "Touch"))

	# Mission objective pill (only visible when active)
	_mission_pill = PanelContainer.new()
	var msb := StyleBoxFlat.new()
	msb.bg_color = Color(0.04, 0.09, 0.14, 0.76)
	msb.border_color = Color(0.18, 0.88, 1.0, 0.85)
	msb.border_width_left = 3
	msb.border_width_top = 1
	msb.border_width_right = 1
	msb.border_width_bottom = 1
	msb.corner_radius_top_right = 8
	msb.corner_radius_bottom_right = 8
	msb.corner_radius_top_left = 2
	msb.corner_radius_bottom_left = 2
	msb.content_margin_left = 10
	msb.content_margin_right = 12
	msb.content_margin_top = 6
	msb.content_margin_bottom = 6
	msb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	msb.shadow_size = 6
	_mission_pill.add_theme_stylebox_override("panel", msb)
	_mission_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mission_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tl.add_child(_mission_pill)

	var m_row := HBoxContainer.new()
	m_row.add_theme_constant_override("separation", 7)
	m_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mission_pill.add_child(m_row)

	_mission_dot = ColorRect.new()
	_mission_dot.color = Color(0.22, 0.94, 1.0)
	_mission_dot.custom_minimum_size = Vector2(7, 7)
	_mission_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m_row.add_child(_mission_dot)

	_mission_lbl = _make_label("", 12, Color(0.84, 0.97, 1.0), 1)
	m_row.add_child(_mission_lbl)

	# =========================================================================
	# TOP-RIGHT: Floating Status Pill (Clock • FPS), Bold Cash & Vector Stars
	# =========================================================================
	var tr := VBoxContainer.new()
	tr.anchor_left = 1.0; tr.anchor_right = 1.0; tr.anchor_top = 0.0; tr.anchor_bottom = 0.0
	tr.offset_left = -228; tr.offset_right = -20; tr.offset_top = 16; tr.offset_bottom = 160
	tr.add_theme_constant_override("separation", 4)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tr)

	# Slim Clock • FPS capsule pill (right-aligned)
	var status_wrap := HBoxContainer.new()
	status_wrap.alignment = BoxContainer.ALIGNMENT_END
	status_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.add_child(status_wrap)

	var status_pill := PanelContainer.new()
	var sps := StyleBoxFlat.new()
	sps.bg_color = Color(0.05, 0.08, 0.13, 0.66)
	sps.border_color = Color(1.0, 1.0, 1.0, 0.16)
	sps.set_border_width_all(1)
	sps.set_corner_radius_all(999)
	sps.content_margin_left = 11
	sps.content_margin_right = 11
	sps.content_margin_top = 3
	sps.content_margin_bottom = 3
	status_pill.add_theme_stylebox_override("panel", sps)
	status_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_wrap.add_child(status_pill)

	var sp_row := HBoxContainer.new()
	sp_row.add_theme_constant_override("separation", 8)
	sp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_pill.add_child(sp_row)

	_clock_lbl = _make_label("17:36", 13, Color(1.0, 0.90, 0.64), 0)
	sp_row.add_child(_clock_lbl)

	var sep_dot := _make_label("•", 12, Color(1.0, 1.0, 1.0, 0.35), 0)
	sp_row.add_child(sep_dot)

	_fps_lbl = _make_label("60 FPS", 12, Color(0.46, 0.92, 0.68), 0)
	sp_row.add_child(_fps_lbl)

	# Bold GTA-style floating Cash Counter (crisp outline & shadow, NO box!)
	_money_lbl = _make_label("$250", 34, Color(0.42, 0.96, 0.56), 5)
	_money_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_money_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.06, 0.08, 0.85))
	tr.add_child(_money_lbl)

	# Custom Vector 5-point Wanted Stars (100% WebGL2-safe, zero missing glyphs!)
	var stars_wrap := HBoxContainer.new()
	stars_wrap.alignment = BoxContainer.ALIGNMENT_END
	stars_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.add_child(stars_wrap)

	_stars_ctrl = WantedStarsControl.new()
	_stars_ctrl.custom_minimum_size = Vector2(142, 26)
	_stars_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stars_wrap.add_child(_stars_ctrl)

	# Cash delta popup (+$100 / +$350 / +$150)
	_money_delta_lbl = _make_label("", 17, Color(0.66, 1.0, 0.72), 3)
	_money_delta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_money_delta_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.82))
	_money_delta_lbl.visible = false
	tr.add_child(_money_delta_lbl)

	# =========================================================================
	# BOTTOM-LEFT: Wide Clipped GPS Radar + Integrated HP & Vehicle Bars
	# =========================================================================
	_map_bezel = PanelContainer.new()
	_map_bezel.anchor_left = 0.0; _map_bezel.anchor_right = 0.0; _map_bezel.anchor_top = 1.0; _map_bezel.anchor_bottom = 1.0
	_map_bezel.offset_left = 20; _map_bezel.offset_right = 264; _map_bezel.offset_top = -194; _map_bezel.offset_bottom = -18
	_map_style = StyleBoxFlat.new()
	_map_style.bg_color = Color(0.04, 0.06, 0.10, 0.90)
	_map_style.border_color = Color(1.0, 1.0, 1.0, 0.22)
	_map_style.set_border_width_all(2)
	_map_style.set_corner_radius_all(11)
	_map_style.content_margin_left = 5
	_map_style.content_margin_right = 5
	_map_style.content_margin_top = 5
	_map_style.content_margin_bottom = 6
	_map_style.shadow_color = Color(0.0, 0.0, 0.0, 0.50)
	_map_style.shadow_size = 10
	_map_bezel.add_theme_stylebox_override("panel", _map_style)
	_map_bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_map_bezel)

	var map_vbox := VBoxContainer.new()
	map_vbox.add_theme_constant_override("separation", 5)
	map_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_bezel.add_child(map_vbox)

	# Clipped radar frame container so nothing can ever bleed outside the bezel!
	var map_holder := Control.new()
	map_holder.custom_minimum_size = Vector2(230, 134)
	map_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_holder.clip_contents = true
	map_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_vbox.add_child(map_holder)

	_minimap = MinimapCanvas.new()
	_minimap.set_anchors_preset(Control.PRESET_FULL_RECT)
	_minimap.clip_contents = true
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_holder.add_child(_minimap)

	# Floating "N" North compass badge pinned inside top-center of radar
	var north_pill := PanelContainer.new()
	north_pill.anchor_left = 0.5; north_pill.anchor_right = 0.5
	north_pill.anchor_top = 0.0; north_pill.anchor_bottom = 0.0
	north_pill.offset_left = -10; north_pill.offset_right = 10
	north_pill.offset_top = 3; north_pill.offset_bottom = 19
	var nsb := StyleBoxFlat.new()
	nsb.bg_color = Color(0.04, 0.06, 0.10, 0.86)
	nsb.border_color = Color(1.0, 0.78, 0.36, 0.65)
	nsb.set_border_width_all(1)
	nsb.set_corner_radius_all(4)
	nsb.content_margin_left = 3; nsb.content_margin_right = 3
	nsb.content_margin_top = 0; nsb.content_margin_bottom = 0
	north_pill.add_theme_stylebox_override("panel", nsb)
	north_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_holder.add_child(north_pill)

	var north_lbl := _make_label("N", 10, Color(1.0, 0.84, 0.44), 0)
	north_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	north_pill.add_child(north_lbl)

	# Zone badge bottom-right inside radar (auto-sizes to text)
	var zone_pill := PanelContainer.new()
	zone_pill.anchor_left = 1.0; zone_pill.anchor_right = 1.0
	zone_pill.anchor_top = 1.0; zone_pill.anchor_bottom = 1.0
	zone_pill.offset_left = -4; zone_pill.offset_right = -4
	zone_pill.offset_top = -19; zone_pill.offset_bottom = -3
	zone_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var zsb := StyleBoxFlat.new()
	zsb.bg_color = Color(0.04, 0.06, 0.10, 0.80)
	zsb.set_corner_radius_all(4)
	zsb.content_margin_left = 6; zsb.content_margin_right = 6
	zsb.content_margin_top = 1; zsb.content_margin_bottom = 1
	zone_pill.add_theme_stylebox_override("panel", zsb)
	zone_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_holder.add_child(zone_pill)

	_zone_lbl = _make_label("CENTRAL PARK", 9, Color(0.86, 0.90, 0.96), 0)
	_zone_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	zone_pill.add_child(_zone_lbl)

	# Integrated HP Bar row (GTA-style directly under radar)
	var bars_row := HBoxContainer.new()
	bars_row.add_theme_constant_override("separation", 6)
	bars_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_vbox.add_child(bars_row)

	var hp_col := HBoxContainer.new()
	hp_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_col.add_theme_constant_override("separation", 4)
	hp_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars_row.add_child(hp_col)

	var hp_tag := _make_label("HP", 10, Color(0.42, 0.94, 0.58), 0)
	hp_col.add_child(hp_tag)

	_hp_bar = ProgressBar.new()
	_hp_bar.min_value = 0; _hp_bar.max_value = 100; _hp_bar.value = 100
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(0, 9)
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var hb_bg := StyleBoxFlat.new()
	hb_bg.bg_color = Color(0.14, 0.17, 0.22, 0.92)
	hb_bg.set_corner_radius_all(3)
	_hp_fill_style = StyleBoxFlat.new()
	_hp_fill_style.bg_color = Color(0.28, 0.88, 0.50)
	_hp_fill_style.set_corner_radius_all(3)
	_hp_bar.add_theme_stylebox_override("background", hb_bg)
	_hp_bar.add_theme_stylebox_override("fill", _hp_fill_style)
	hp_col.add_child(_hp_bar)

	_hp_val_lbl = _make_label("100", 10, Color(0.86, 0.92, 0.88), 0)
	_hp_val_lbl.custom_minimum_size = Vector2(22, 0)
	_hp_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_col.add_child(_hp_val_lbl)

	# Vehicle health bar (compact sibling shown while driving)
	_veh_bar_row = HBoxContainer.new()
	_veh_bar_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_veh_bar_row.add_theme_constant_override("separation", 4)
	_veh_bar_row.visible = false
	_veh_bar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars_row.add_child(_veh_bar_row)

	var v_tag := _make_label("CAR", 10, Color(0.36, 0.84, 1.0), 0)
	_veh_bar_row.add_child(v_tag)

	_veh_bar = ProgressBar.new()
	_veh_bar.min_value = 0; _veh_bar.max_value = 100; _veh_bar.value = 100
	_veh_bar.show_percentage = false
	_veh_bar.custom_minimum_size = Vector2(0, 9)
	_veh_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_veh_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var vb_bg := StyleBoxFlat.new()
	vb_bg.bg_color = Color(0.14, 0.17, 0.22, 0.92)
	vb_bg.set_corner_radius_all(3)
	_veh_fill_style = StyleBoxFlat.new()
	_veh_fill_style.bg_color = Color(0.24, 0.78, 1.0)
	_veh_fill_style.set_corner_radius_all(3)
	_veh_bar.add_theme_stylebox_override("background", vb_bg)
	_veh_bar.add_theme_stylebox_override("fill", _veh_fill_style)
	_veh_bar_row.add_child(_veh_bar)

	_veh_val_lbl = _make_label("100", 10, Color(0.82, 0.92, 0.98), 0)
	_veh_val_lbl.custom_minimum_size = Vector2(22, 0)
	_veh_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_veh_bar_row.add_child(_veh_val_lbl)

	# =========================================================================
	# BOTTOM-RIGHT: Racing Arc-Gauge Speedometer (visible when driving)
	# =========================================================================
	_speed_gauge = SpeedometerGauge.new()
	_speed_gauge.anchor_left = 1.0; _speed_gauge.anchor_right = 1.0; _speed_gauge.anchor_top = 1.0; _speed_gauge.anchor_bottom = 1.0
	_speed_gauge.offset_left = -168; _speed_gauge.offset_right = -20; _speed_gauge.offset_top = -146; _speed_gauge.offset_bottom = -16
	_speed_gauge.visible = false
	_speed_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_speed_gauge)

	# =========================================================================
	# CENTER-BOTTOM: Styled [E] Interaction Prompt Pill
	# =========================================================================
	_prompt_pill = PanelContainer.new()
	_prompt_pill.anchor_left = 0.5; _prompt_pill.anchor_right = 0.5; _prompt_pill.anchor_top = 1.0; _prompt_pill.anchor_bottom = 1.0
	_prompt_pill.offset_left = -20; _prompt_pill.offset_right = 20; _prompt_pill.offset_top = -68; _prompt_pill.offset_bottom = -32
	_prompt_pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.04, 0.06, 0.11, 0.78)
	psb.border_color = Color(1.0, 0.78, 0.36, 0.45)
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(999)
	psb.content_margin_left = 8; psb.content_margin_right = 14
	psb.content_margin_top = 5; psb.content_margin_bottom = 5
	psb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	psb.shadow_size = 8
	_prompt_pill.add_theme_stylebox_override("panel", psb)
	_prompt_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_pill.visible = false
	root.add_child(_prompt_pill)

	var p_row := HBoxContainer.new()
	p_row.alignment = BoxContainer.ALIGNMENT_CENTER
	p_row.add_theme_constant_override("separation", 8)
	p_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_pill.add_child(p_row)

	var e_cap := PanelContainer.new()
	var ecs := StyleBoxFlat.new()
	ecs.bg_color = Color(1.0, 0.74, 0.28)
	ecs.set_corner_radius_all(5)
	ecs.content_margin_left = 7; ecs.content_margin_right = 7
	ecs.content_margin_top = 1; ecs.content_margin_bottom = 1
	e_cap.add_theme_stylebox_override("panel", ecs)
	var e_lbl := _make_label("E", 12, Color(0.08, 0.06, 0.04), 0)
	e_cap.add_child(e_lbl)
	p_row.add_child(e_cap)

	_prompt_text_lbl = _make_label("Enter Coupe", 13, Color(0.96, 0.97, 1.0), 0)
	p_row.add_child(_prompt_text_lbl)

	# =========================================================================
	# TOP-CENTER: Frosted Notification Toast Pill
	# =========================================================================
	_notif_pill = PanelContainer.new()
	_notif_pill.anchor_left = 0.5; _notif_pill.anchor_right = 0.5; _notif_pill.anchor_top = 0.0; _notif_pill.anchor_bottom = 0.0
	_notif_pill.offset_left = -20; _notif_pill.offset_right = 20; _notif_pill.offset_top = 18; _notif_pill.offset_bottom = 52
	_notif_pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var nps := StyleBoxFlat.new()
	nps.bg_color = Color(0.05, 0.08, 0.14, 0.84)
	nps.border_color = Color(1.0, 0.78, 0.34, 0.85)
	nps.border_width_left = 3; nps.border_width_right = 3
	nps.border_width_top = 1; nps.border_width_bottom = 1
	nps.set_corner_radius_all(8)
	nps.content_margin_left = 14; nps.content_margin_right = 14
	nps.content_margin_top = 6; nps.content_margin_bottom = 6
	nps.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	nps.shadow_size = 8
	_notif_pill.add_theme_stylebox_override("panel", nps)
	_notif_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notif_pill.visible = false
	root.add_child(_notif_pill)

	_notif_lbl = _make_label("", 14, Color(1.0, 0.90, 0.56), 0)
	_notif_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notif_pill.add_child(_notif_lbl)

	# --- TOUCH CONTROLS (mobile/web + [M] toggle) ---
	_build_touch_controls(root)


func _build_touch_controls(root: Control) -> void:
	_touch_root = Control.new()
	_touch_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_root.visible = GameManager.is_touch_mode
	root.add_child(_touch_root)

	_foot_touch = Control.new()
	_foot_touch.set_anchors_preset(Control.PRESET_FULL_RECT)
	_foot_touch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_root.add_child(_foot_touch)

	_stick_base = Panel.new()
	_stick_base.anchor_left = 0.0; _stick_base.anchor_right = 0.0; _stick_base.anchor_top = 1.0; _stick_base.anchor_bottom = 1.0
	_stick_base.offset_left = 282; _stick_base.offset_right = 408; _stick_base.offset_top = -156; _stick_base.offset_bottom = -30
	var sb_style := StyleBoxFlat.new()
	sb_style.bg_color = Color(0.06, 0.09, 0.14, 0.46)
	sb_style.border_color = Color(1.0, 1.0, 1.0, 0.30)
	sb_style.set_border_width_all(2)
	sb_style.set_corner_radius_all(63)
	_stick_base.add_theme_stylebox_override("panel", sb_style)
	_foot_touch.add_child(_stick_base)

	_stick_knob = Panel.new()
	_stick_knob.position = Vector2(36, 36)
	_stick_knob.size = Vector2(54, 54)
	var sk_style := StyleBoxFlat.new()
	sk_style.bg_color = Color(1.0, 0.82, 0.46, 0.65)
	sk_style.set_corner_radius_all(27)
	_stick_knob.add_theme_stylebox_override("panel", sk_style)
	_stick_base.add_child(_stick_knob)

	_foot_touch.add_child(_make_touch_btn("JUMP", Vector2(-120, -170), Vector2(88, 60), func(down): if down: GameManager.touch_jump_pressed = true))
	_foot_touch.add_child(_make_touch_btn("RUN", Vector2(-220, -170), Vector2(84, 60), func(down): GameManager.touch_sprint = down))
	_foot_touch.add_child(_make_touch_btn("CAR", Vector2(-120, -245), Vector2(88, 60), func(down): if down: GameManager.touch_interact_pressed = true))

	_car_touch = Control.new()
	_car_touch.set_anchors_preset(Control.PRESET_FULL_RECT)
	_car_touch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_car_touch.visible = false
	_touch_root.add_child(_car_touch)

	_car_touch.add_child(_make_touch_btn("<", Vector2(282, -135), Vector2(82, 82), func(down): GameManager.touch_steer = -1.0 if down else (0.0 if GameManager.touch_steer < 0 else GameManager.touch_steer), Control.PRESET_BOTTOM_LEFT))
	_car_touch.add_child(_make_touch_btn(">", Vector2(374, -135), Vector2(82, 82), func(down): GameManager.touch_steer = 1.0 if down else (0.0 if GameManager.touch_steer > 0 else GameManager.touch_steer), Control.PRESET_BOTTOM_LEFT))
	_car_touch.add_child(_make_touch_btn("GAS", Vector2(-115, -242), Vector2(92, 86), func(down): GameManager.touch_gas = down))
	_car_touch.add_child(_make_touch_btn("BRK", Vector2(-220, -218), Vector2(86, 64), func(down): GameManager.touch_brake = down))
	_car_touch.add_child(_make_touch_btn("DRIFT", Vector2(-220, -292), Vector2(86, 60), func(down): GameManager.touch_handbrake = down))
	_car_touch.add_child(_make_touch_btn("EXIT", Vector2(-115, -310), Vector2(92, 54), func(down): if down: GameManager.touch_interact_pressed = true))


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
	st.bg_color = Color(0.06, 0.09, 0.14, 0.68)
	st.border_color = Color(1.0, 1.0, 1.0, 0.28)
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
	if _stars_ctrl:
		_stars_ctrl.queue_redraw()

	# Flashing siren border around radar when wanted!
	if _map_style:
		if GameManager.wanted_stars > 0:
			var flip := int(Time.get_ticks_msec() / 220) % 2 == 0
			_map_style.border_color = Color(1.0, 0.22, 0.24, 0.95) if flip else Color(0.20, 0.56, 1.0, 0.95)
		else:
			_map_style.border_color = Color(1.0, 1.0, 1.0, 0.22)

	# Zone label inside radar
	if _zone_lbl:
		_zone_lbl.text = _get_zone_name(GameManager.get_player_focus_pos())

	if GameManager.day_night:
		_clock_lbl.text = GameManager.day_night.get_clock_string()

	var fps_i := int(round(GameManager.fps_smooth))
	_fps_lbl.text = "%d FPS" % fps_i
	var fps_col := Color(0.46, 0.94, 0.64) if fps_i >= 50 else (Color(1.0, 0.80, 0.34) if fps_i >= 28 else Color(1.0, 0.42, 0.38))
	_fps_lbl.add_theme_color_override("font_color", fps_col)

	# Pulsing cyan mission beacon dot
	if _mission_pill:
		var has_m := not GameManager.mission_text.is_empty()
		_mission_pill.visible = has_m
		if has_m:
			_mission_lbl.text = GameManager.mission_text
			var pulse := 0.55 + 0.45 * sin(float(Time.get_ticks_msec()) * 0.008)
			_mission_dot.color = Color(0.22, 0.94, 1.0, pulse)

	# Driving state: Speedometer arc gauge + Car Integrity bar
	var driving := GameManager.active_car != null and is_instance_valid(GameManager.active_car)
	_speed_gauge.visible = driving
	_veh_bar_row.visible = driving
	_foot_touch.visible = not driving
	_car_touch.visible = driving

	if driving:
		var car: CarController = GameManager.active_car
		_speed_gauge.speed_kmh = car.speed_kmh
		_speed_gauge.is_drifting = car.is_drifting
		_speed_gauge.car_label = car.car_type.to_upper()
		_speed_gauge.queue_redraw()
		_veh_bar.value = car.health
		_veh_val_lbl.text = "%d" % int(round(car.health))
		_veh_fill_style.bg_color = _bar_color_vehicle(car.health)
		_prompt_pill.visible = true
		_prompt_text_lbl.text = "Exit %s" % car.car_type.capitalize()
	elif GameManager.player and is_instance_valid(GameManager.player) and GameManager.player.nearest_car:
		var nc: CarController = GameManager.player.nearest_car
		_prompt_pill.visible = true
		_prompt_text_lbl.text = "Enter %s" % nc.car_type.capitalize()
	else:
		_prompt_pill.visible = false

	# Low-HP bar pulse
	if GameManager.health <= 30.0:
		var hp_p := 0.65 + 0.35 * sin(float(Time.get_ticks_msec()) * 0.012)
		_hp_fill_style.bg_color = Color(1.0, 0.24, 0.24, hp_p)

	# Money delta popup animation
	if _money_delta_timer > 0.0:
		_money_delta_timer -= delta
		var a := clampf(_money_delta_timer / 0.8, 0.0, 1.0)
		_money_delta_lbl.modulate.a = a
		if _money_delta_timer <= 0.0:
			_money_delta_lbl.visible = false

	# Toast notification fade
	if _notif_timer > 0.0:
		_notif_timer -= delta
		var na := clampf(_notif_timer / 0.5, 0.0, 1.0)
		_notif_pill.modulate.a = na
		if _notif_timer <= 0.0:
			_notif_pill.visible = false


func _refresh_stats() -> void:
	var hp := clampf(GameManager.health, 0.0, 100.0)
	_hp_bar.value = hp
	_hp_val_lbl.text = "%d" % int(round(hp))
	if hp > 55.0:
		_hp_fill_style.bg_color = Color(0.28, 0.88, 0.50)
	elif hp > 30.0:
		_hp_fill_style.bg_color = Color(1.0, 0.72, 0.24)
	else:
		_hp_fill_style.bg_color = Color(1.0, 0.28, 0.26)

	var new_money := GameManager.money
	_money_lbl.text = "$%d" % new_money
	if _last_money >= 0 and new_money != _last_money:
		var diff := new_money - _last_money
		_money_delta_lbl.text = ("+$%d" % diff) if diff > 0 else ("-$%d" % absi(diff))
		_money_delta_lbl.add_theme_color_override("font_color", Color(0.60, 1.0, 0.68) if diff > 0 else Color(1.0, 0.45, 0.42))
		_money_delta_lbl.visible = true
		_money_delta_lbl.modulate.a = 1.0
		_money_delta_timer = 2.6
	_last_money = new_money

	if _stars_ctrl:
		_stars_ctrl.stars = GameManager.wanted_stars
		_stars_ctrl.queue_redraw()


func _show_notification(text: String) -> void:
	_notif_lbl.text = text
	_notif_pill.visible = true
	_notif_pill.modulate.a = 1.0
	_notif_timer = 3.5


func _bar_color_vehicle(v_hp: float) -> Color:
	if v_hp > 55.0:
		return Color(0.24, 0.78, 1.0)
	if v_hp > 30.0:
		return Color(1.0, 0.72, 0.24)
	return Color(1.0, 0.30, 0.26)


func _get_zone_name(pos: Vector3) -> String:
	for bx in 3:
		for bz in 3:
			var cx: float = CityLayout.BLOCK_CENTERS[bx]
			var cz: float = CityLayout.BLOCK_CENTERS[bz]
			if absf(pos.x - cx) <= 44.0 and absf(pos.z - cz) <= 44.0:
				var bt := CityLayout.block_type(bx, bz)
				if bt == "park":
					return "CENTRAL PARK"
				if bt == "gas":
					return "SOLMAR FUEL"
				if bt == "parking":
					return "SKYLINE LOT"
				if bt == "boutique":
					return "BOUTIQUE ALLEY"
				return "SOLMAR BLOCK"
	if absf(pos.z - 45.0) <= 12.0 or absf(pos.z + 45.0) <= 12.0:
		return "SOLMAR AVE"
	if absf(pos.x - 45.0) <= 12.0 or absf(pos.x + 45.0) <= 12.0:
		return "PALM BLVD"
	return "SOLMAR DISTRICT"


func _make_keycap_hint(key_txt: String, desc_txt: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var cap := PanelContainer.new()
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(0.06, 0.09, 0.14, 0.68)
	cs.border_color = Color(1.0, 1.0, 1.0, 0.26)
	cs.set_border_width_all(1)
	cs.set_corner_radius_all(4)
	cs.content_margin_left = 4; cs.content_margin_right = 4
	cs.content_margin_top = 1; cs.content_margin_bottom = 1
	cap.add_theme_stylebox_override("panel", cs)
	cap.add_child(_make_label(key_txt, 9, Color(1.0, 0.96, 0.88), 0))
	row.add_child(cap)

	var desc := _make_label(desc_txt, 10, Color(0.90, 0.93, 0.98, 0.82), 2)
	desc.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.65))
	row.add_child(desc)
	return row


func _make_label(txt: String, fsize: int, col: Color, outline_sz: int = 1) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	if outline_sz > 0:
		l.add_theme_constant_override("outline_size", outline_sz)
		l.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.68))
	l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.65))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l


# =============================================================================
# CUSTOM VECTOR WANTED STARS (100% WebGL2 / mobile safe — zero font glyph bugs!)
# =============================================================================
class WantedStarsControl extends Control:
	var stars: int = 0

	func _draw() -> void:
		var count := 5
		var outer_r := 9.8
		var inner_r := 4.4
		var spacing := 27.0
		var start_x := size.x - 13.0 - (count - 1) * spacing
		var cy := size.y * 0.5
		var t_ms := Time.get_ticks_msec()
		var flash := int(t_ms / 240) % 2 == 0

		for i in count:
			var cx := start_x + i * spacing
			var active := i < stars
			var s_mul := 1.0
			if active:
				s_mul = 1.0 + 0.09 * sin(float(t_ms) * 0.011 + float(i) * 0.55)
			var pts := _star_points(Vector2(cx, cy), outer_r * s_mul, inner_r * s_mul)
			var outline := pts.duplicate()
			outline.append(pts[0])

			if active:
				var glow_col := Color(1.0, 0.24, 0.24, 0.28) if flash else Color(0.24, 0.62, 1.0, 0.28)
				draw_circle(Vector2(cx, cy), outer_r * 1.28, glow_col)
				var fill_col := Color(1.0, 0.86, 0.28) if (stars < 2 or flash) else Color(1.0, 0.96, 0.82)
				draw_colored_polygon(pts, fill_col)
				draw_polyline(outline, Color(0.18, 0.12, 0.02, 0.95), 1.4, true)
			else:
				draw_colored_polygon(pts, Color(0.03, 0.05, 0.09, 0.42))
				draw_polyline(outline, Color(0.0, 0.0, 0.0, 0.55), 2.4, true)
				draw_polyline(outline, Color(1.0, 1.0, 1.0, 0.55), 1.1, true)

	func _star_points(center: Vector2, r_out: float, r_in: float) -> PackedVector2Array:
		var arr := PackedVector2Array()
		for k in 10:
			var ang := -PI * 0.5 + float(k) * (PI / 5.0)
			var r := r_out if k % 2 == 0 else r_in
			arr.append(center + Vector2(cos(ang), sin(ang)) * r)
		return arr


# =============================================================================
# CUSTOM RACING ARC-GAUGE SPEEDOMETER
# =============================================================================
class SpeedometerGauge extends Control:
	var speed_kmh: float = 0.0
	var is_drifting: bool = false
	var car_label: String = "COUPE"

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.58)
		var r := 52.0
		var start_ang := deg_to_rad(145.0)
		var sweep_ang := deg_to_rad(250.0)
		var max_spd := 150.0
		var frac := clampf(speed_kmh / max_spd, 0.0, 1.0)

		# Smoked glass dial disc
		draw_circle(c, r + 10.0, Color(0.04, 0.06, 0.11, 0.80))
		draw_arc(c, r + 10.0, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.16), 1.5, true)

		# Background speed track
		draw_arc(c, r, start_ang, start_ang + sweep_ang, 40, Color(1.0, 1.0, 1.0, 0.14), 7.5, true)

		# Active speed arc (coastal cyan -> amber -> coral redline)
		var arc_col := Color(0.24, 0.88, 0.96)
		if frac > 0.72:
			arc_col = Color(1.0, 0.32, 0.28)
		elif frac > 0.42:
			arc_col = Color(1.0, 0.74, 0.26)
		if frac > 0.005:
			draw_arc(c, r, start_ang, start_ang + sweep_ang * frac, 40, arc_col, 7.5, true)
			var tip_a := start_ang + sweep_ang * frac
			var tip := c + Vector2(cos(tip_a), sin(tip_a)) * r
			draw_circle(tip, 4.5, Color(1.0, 0.96, 0.88))

		# Radial tick marks
		for t in 9:
			var tf := float(t) / 8.0
			var ta := start_ang + sweep_ang * tf
			var p0 := c + Vector2(cos(ta), sin(ta)) * (r - 12.0)
			var p1 := c + Vector2(cos(ta), sin(ta)) * (r - 6.0)
			draw_line(p0, p1, Color(1.0, 1.0, 1.0, 0.55 if t % 2 == 0 else 0.26), 1.5 if t % 2 == 0 else 1.0)

		var font: Font = ThemeDB.fallback_font
		if font:
			var spd_txt := "%d" % int(round(speed_kmh))
			draw_string(font, c + Vector2(-42, 7), spd_txt, HORIZONTAL_ALIGNMENT_CENTER, 84, 30, Color(1.0, 0.98, 0.94))
			draw_string(font, c + Vector2(-36, 23), "KM/H", HORIZONTAL_ALIGNMENT_CENTER, 72, 10, Color(0.76, 0.82, 0.90))
			if is_drifting:
				draw_rect(Rect2(c + Vector2(-26, 29), Vector2(52, 16)), Color(1.0, 0.36, 0.24, 0.92), true)
				draw_string(font, c + Vector2(-26, 41), "DRIFT", HORIZONTAL_ALIGNMENT_CENTER, 52, 10, Color(1.0, 0.98, 0.94))
			else:
				draw_string(font, c + Vector2(-42, 41), car_label, HORIZONTAL_ALIGNMENT_CENTER, 84, 9, Color(1.0, 0.78, 0.38, 0.92))


# =============================================================================
# CARTOGRAPHIC CLIPPED GPS RADAR MINIMAP
# =============================================================================
class MinimapCanvas extends Control:
	func _draw() -> void:
		var sz := size
		if sz.x < 10 or sz.y < 10:
			return
		var c := sz * 0.5
		var view_half_x := 112.0  # meters horizontally visible (half-width)
		var sc := (sz.x * 0.5) / view_half_x
		var focus := GameManager.get_player_focus_pos()
		var yaw := GameManager.get_player_focus_yaw()
		var t_ms := Time.get_ticks_msec()

		# Deep coastal-slate background
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.08, 0.11, 0.15, 1.0))

		# Subtle 45m tactical grid
		var grid_col := Color(1.0, 1.0, 1.0, 0.035)
		var gx := -225.0
		while gx <= 225.0:
			var px := _w2m(Vector2(gx, focus.z), focus, c, sc).x
			draw_line(Vector2(px, 0), Vector2(px, sz.y), grid_col, 1.0)
			gx += 45.0
		var gz := -225.0
		while gz <= 225.0:
			var py := _w2m(Vector2(focus.x, gz), focus, c, sc).y
			draw_line(Vector2(0, py), Vector2(sz.x, py), grid_col, 1.0)
			gz += 45.0

		# Perimeter skyline outer blocks
		var outer_col := Color(0.15, 0.19, 0.25)
		var outer_rects: Array[Rect2] = [
			Rect2(-196, -196, 392, 48),
			Rect2(-196, 148, 392, 48),
			Rect2(-196, -148, 48, 296),
			Rect2(148, -148, 48, 296),
		]
		for orc in outer_rects:
			var rtl := _w2m(orc.position, focus, c, sc)
			draw_rect(Rect2(rtl, orc.size * sc), outer_col)

		# Road asphalt network + curb edges + yellow center dashes
		var rw := CityLayout.ROAD_WIDTH * sc
		var curb_w := (CityLayout.ROAD_WIDTH + 3.2) * sc
		var road_col := Color(0.24, 0.28, 0.34)
		var curb_col := Color(0.16, 0.19, 0.24)
		var dash_col := Color(0.86, 0.72, 0.26, 0.48)
		for r in CityLayout.ROAD_CENTERS:
			var ph := _w2m(Vector2(-146, r), focus, c, sc)
			draw_rect(Rect2(ph.x, ph.y - curb_w * 0.5, 292 * sc, curb_w), curb_col)
			var pv := _w2m(Vector2(r, -146), focus, c, sc)
			draw_rect(Rect2(pv.x - curb_w * 0.5, pv.y, curb_w, 292 * sc), curb_col)
		for r in CityLayout.ROAD_CENTERS:
			var ph := _w2m(Vector2(-146, r), focus, c, sc)
			draw_rect(Rect2(ph.x, ph.y - rw * 0.5, 292 * sc, rw), road_col)
			draw_line(Vector2(ph.x, ph.y), Vector2(ph.x + 292 * sc, ph.y), dash_col, 1.0)
			var pv := _w2m(Vector2(r, -146), focus, c, sc)
			draw_rect(Rect2(pv.x - rw * 0.5, pv.y, rw, 292 * sc), road_col)
			draw_line(Vector2(pv.x, pv.y), Vector2(pv.x, pv.y + 292 * sc), dash_col, 1.0)

		# City blocks with realistic building footprints, alleys & landmark details
		var font: Font = ThemeDB.fallback_font
		for bx in 3:
			for bz in 3:
				var bcx: float = CityLayout.BLOCK_CENTERS[bx]
				var bcz: float = CityLayout.BLOCK_CENTERS[bz]
				var bt := CityLayout.block_type(bx, bz)
				var tl := _w2m(Vector2(bcx - 34, bcz - 34), focus, c, sc)
				var bsz := Vector2(68, 68) * sc
				if bt == "park":
					draw_rect(Rect2(tl, bsz), Color(0.16, 0.38, 0.22))
					draw_rect(Rect2(tl, bsz), Color(0.28, 0.56, 0.34, 0.5), false, 1.0)
					# Cross paths + central fountain circle
					var pc := _w2m(Vector2(bcx, bcz), focus, c, sc)
					draw_rect(Rect2(pc.x - 4 * sc, tl.y, 8 * sc, bsz.y), Color(0.46, 0.44, 0.40, 0.65))
					draw_rect(Rect2(tl.x, pc.y - 4 * sc, bsz.x, 8 * sc), Color(0.46, 0.44, 0.40, 0.65))
					draw_circle(pc, 7.5 * sc, Color(0.24, 0.58, 0.72))
				elif bt == "gas":
					draw_rect(Rect2(tl, bsz), Color(0.22, 0.21, 0.23))
					var canopy := _w2m(Vector2(bcx - 16, bcz - 10), focus, c, sc)
					draw_rect(Rect2(canopy, Vector2(32, 18) * sc), Color(0.84, 0.42, 0.22))
					if font:
						draw_string(font, _w2m(Vector2(bcx - 4, bcz + 22), focus, c, sc), "F", HORIZONTAL_ALIGNMENT_CENTER, 10, 9, Color(1.0, 0.78, 0.42))
				elif bt == "parking":
					draw_rect(Rect2(tl, bsz), Color(0.20, 0.24, 0.30))
					# Subtle parking bay markings
					for row_i in 2:
						var ly := bcz - 18 + row_i * 22
						for bay_i in 4:
							var bxw := bcx - 24 + bay_i * 12
							var p0 := _w2m(Vector2(bxw, ly), focus, c, sc)
							draw_line(p0, p0 + Vector2(0, 8 * sc), Color(0.8, 0.86, 0.94, 0.30), 1.0)
					var diner := _w2m(Vector2(bcx + 8, bcz - 28), focus, c, sc)
					draw_rect(Rect2(diner, Vector2(22, 12) * sc), Color(0.32, 0.56, 0.62))
					if font:
						draw_string(font, _w2m(Vector2(bcx - 16, bcz + 22), focus, c, sc), "P", HORIZONTAL_ALIGNMENT_CENTER, 10, 9, Color(0.62, 0.84, 1.0))
				else:
					# Sidewalk base + 2x2 building footprints separated by explorable 6m alleys!
					draw_rect(Rect2(tl, bsz), Color(0.15, 0.18, 0.22))
					var b_col := Color(0.28, 0.32, 0.39)
					var b_edge := Color(0.42, 0.48, 0.56, 0.42)
					var offsets: Array[Vector2] = [
						Vector2(-30, -30), Vector2(4, -30),
						Vector2(-30, 4),   Vector2(4, 4),
					]
					for off in offsets:
						var bt_pos := _w2m(Vector2(bcx, bcz) + off, focus, c, sc)
						var br := Rect2(bt_pos, Vector2(26, 26) * sc)
						draw_rect(br, b_col)
						draw_rect(br, b_edge, false, 1.0)

		# Directional FOV cone radiating forward from player arrow
		var dir2 := Vector2(-sin(yaw), -cos(yaw))
		var right2 := Vector2(dir2.y, -dir2.x)
		var cone := PackedVector2Array([
			c,
			c + dir2 * 34.0 - right2 * 18.0,
			c + dir2 * 34.0 + right2 * 18.0,
		])
		draw_colored_polygon(cone, Color(1.0, 0.90, 0.62, 0.10))

		# Pedestrians (tiny soft dots)
		for pd in GameManager.ped_positions:
			var mp := _w2m(Vector2(pd.x, pd.z), focus, c, sc)
			if Rect2(Vector2.ZERO, sz).has_point(mp):
				draw_circle(mp, 1.4, Color(0.84, 0.90, 0.88, 0.58))

		# Parked cars (cool sky ticks)
		for pp in GameManager.parked_positions:
			var mp := _w2m(Vector2(pp.x, pp.z), focus, c, sc)
			if Rect2(Vector2.ZERO, sz).has_point(mp):
				draw_circle(mp, 2.0, Color(0.50, 0.78, 0.98, 0.82))

		# Traffic cars (warm cream dots)
		for tp in GameManager.traffic_positions:
			var mp := _w2m(Vector2(tp.x, tp.z), focus, c, sc)
			if Rect2(Vector2.ZERO, sz).has_point(mp):
				draw_circle(mp, 2.5, Color(0.96, 0.90, 0.62))

		# Golden briefcase pickups (pulsing diamonds)
		var pk_p := 0.7 + 0.3 * sin(float(t_ms) * 0.008)
		for pk in GameManager.pickup_positions:
			var mp := _w2m(Vector2(pk.x, pk.z), focus, c, sc)
			if Rect2(Vector2.ZERO, sz).has_point(mp):
				var dm := PackedVector2Array([
					mp + Vector2(0, -4.0), mp + Vector2(3.6, 0),
					mp + Vector2(0, 4.0),  mp + Vector2(-3.6, 0),
				])
				draw_colored_polygon(dm, Color(1.0, 0.84, 0.22, pk_p))
				draw_polyline(PackedVector2Array([dm[0], dm[1], dm[2], dm[3], dm[0]]), Color(0.18, 0.12, 0.02, 0.9), 1.0)

		# Active Mission Checkpoint (edge-clamped pulsing cyan ring)
		if GameManager.mission_checkpoint != Vector3.ZERO:
			var mcp := _w2m(Vector2(GameManager.mission_checkpoint.x, GameManager.mission_checkpoint.z), focus, c, sc)
			mcp = Vector2(clampf(mcp.x, 8, sz.x - 8), clampf(mcp.y, 8, sz.y - 8))
			var ring_r := 4.8 + 1.8 * sin(float(t_ms) * 0.009)
			draw_arc(mcp, ring_r, 0, TAU, 18, Color(0.18, 0.95, 1.0, 0.95), 2.0, true)
			draw_circle(mcp, 2.2, Color(0.75, 1.0, 1.0))

		# Police cruisers (flashing red/blue halo blips, clamped to radar edge)
		var p_flip := int(t_ms / 160) % 2 == 0
		var p_col := Color(1.0, 0.16, 0.18) if p_flip else Color(0.20, 0.56, 1.0)
		var p_halo := Color(1.0, 0.16, 0.18, 0.34) if p_flip else Color(0.20, 0.56, 1.0, 0.34)
		for pol in GameManager.police_positions:
			var mp := _w2m(Vector2(pol.x, pol.z), focus, c, sc)
			mp = Vector2(clampf(mp.x, 8, sz.x - 8), clampf(mp.y, 8, sz.y - 8))
			draw_circle(mp, 6.2, p_halo)
			draw_circle(mp, 3.6, p_col)

		# Player chevron at center
		var pts := PackedVector2Array([
			c + dir2 * 8.5,
			c - dir2 * 6.0 - right2 * 5.2,
			c - dir2 * 2.8,
			c - dir2 * 6.0 + right2 * 5.2,
		])
		draw_colored_polygon(pts, Color(1.0, 0.98, 0.92))
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.06, 0.08, 0.12), 1.5, true)

		# Crisp inner border vignette
		draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 1.0, 1.0, 0.14), false, 1.0)

	func _w2m(wp: Vector2, focus: Vector3, center: Vector2, sc: float) -> Vector2:
		return center + (wp - Vector2(focus.x, focus.z)) * sc
