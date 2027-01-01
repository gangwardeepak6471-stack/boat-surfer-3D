class_name HUDController
extends Control
## Strictly corner-anchored landscape HUD verified for 16:9 and wide 20:9 (2400x1080) Android displays.
## Top-Left (0,0): Distance, Biome, compact Hull bar
## Top-Right (1,0): Coins, (Relics / FPS), Pause (||)
## Bottom-Left (0,1): BRAKE indicator + one-tap CALIBRATE button (+ optional touch arrows)
## Bottom-Center (0.5,1): Slim live TILT PHONE TO STEER needle bar
## Bottom-Right (1,1): Speed (km/h), Nitro bar, glowing BOOST button
## Zero-GC cached string updates: labels mutate ONLY when integer values change.

signal pause_pressed
signal nitro_button_pressed

var _tl_panel: PanelContainer
var _tr_box: HBoxContainer
var _bl_box: HBoxContainer
var _bc_box: VBoxContainer
var _br_panel: PanelContainer

var _speed_lbl: Label
var _dist_lbl: Label
var _coins_lbl: Label
var _relics_lbl: Label
var _fps_lbl: Label
var _biome_lbl: Label
var _combo_lbl: Label
var _buff_lbl: Label
var _brake_badge: PanelContainer
var _brake_lbl: Label
var _cal_btn: Button
var _nitro_bar: ProgressBar
var _nitro_btn: Button
var _hull_bar: ProgressBar
var _droplet_rect: ColorRect
var _droplet_mat: ShaderMaterial
var _touch_btns_box: HBoxContainer
var _steer_track: Panel
var _steer_needle: ColorRect
var _margin: MarginContainer
var _safe_area: Control

# Cached primitives to avoid per-frame string allocations
var _last_speed_int: int = -1
var _last_dist_int: int = -1
var _last_coins_int: int = -1
var _last_relics_int: int = -1
var _last_fps_int: int = -1
var _last_scale_pct: int = -1
var _last_biome: int = -1
var _last_mult: int = -1
var _last_hull: int = -1
var _last_nitro_int: int = -1
var _last_braking: bool = false
var _combo_popup_timer: float = 0.0
var _cal_flash_timer: float = 0.0
var _shader_t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_full_rect(self)
	_build_hud()
	if get_viewport() != null:
		get_viewport().size_changed.connect(_on_viewport_resized)
	GameState.near_miss_triggered.connect(_on_near_miss)
	InputManager.calibration_completed.connect(_on_calibrated)
	refresh_control_visibility()

func _set_full_rect(c: Control) -> void:
	c.anchor_left = 0.0
	c.anchor_top = 0.0
	c.anchor_right = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = 0.0
	c.offset_top = 0.0
	c.offset_right = 0.0
	c.offset_bottom = 0.0

func _on_viewport_resized() -> void:
	if _margin != null:
		UIManager.apply_safe_area_margins(_margin, 14)

func _build_hud() -> void:
	# Screen-edge water droplet overlay filling full viewport
	_droplet_rect = ColorRect.new()
	_droplet_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_droplet_mat = ShaderMaterial.new()
	_droplet_mat.shader = load("res://Shaders/screen_droplets.gdshader") as Shader
	_droplet_rect.material = _droplet_mat
	add_child(_droplet_rect)
	_set_full_rect(_droplet_rect)

	# Full-rect SafeArea container (explicitly anchored AFTER add_child!)
	_margin = MarginContainer.new()
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_margin)
	_set_full_rect(_margin)
	UIManager.apply_safe_area_margins(_margin, 14)

	_safe_area = Control.new()
	_safe_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_safe_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_margin.add_child(_safe_area)

	# --- 1) TOP-LEFT (anchor 0, 0): Distance + Biome + Hull bar ---
	_tl_panel = PanelContainer.new()
	_tl_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tl_panel.add_theme_stylebox_override("panel", UIManager.make_panel_style(Color(0.03, 0.11, 0.11, 0.72), Color(0.24, 0.76, 0.62, 0.45), 12, 1))
	_safe_area.add_child(_tl_panel)
	_tl_panel.anchor_left = 0.0
	_tl_panel.anchor_top = 0.0
	_tl_panel.anchor_right = 0.0
	_tl_panel.anchor_bottom = 0.0
	_tl_panel.grow_horizontal = Control.GROW_DIRECTION_END
	_tl_panel.grow_vertical = Control.GROW_DIRECTION_END
	_tl_panel.position = Vector2.ZERO

	var tl_vb: VBoxContainer = VBoxContainer.new()
	tl_vb.add_theme_constant_override("separation", 3)
	_tl_panel.add_child(tl_vb)
	var tl_row: HBoxContainer = HBoxContainer.new()
	tl_row.add_theme_constant_override("separation", 10)
	tl_vb.add_child(tl_row)
	_dist_lbl = UIManager.make_label("0 m", 24, Color.WHITE)
	tl_row.add_child(_dist_lbl)
	_biome_lbl = UIManager.make_label("JUNGLE TRIBUTARY", 12, UIManager.COL_TEAL)
	tl_row.add_child(_biome_lbl)
	_hull_bar = ProgressBar.new()
	_hull_bar.custom_minimum_size = Vector2(150, 10)
	_hull_bar.show_percentage = false
	tl_vb.add_child(_hull_bar)

	# --- 2) TOP-RIGHT (anchor 1, 0): Coins + Relics/FPS + Pause (||) ---
	_tr_box = HBoxContainer.new()
	_tr_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tr_box.add_theme_constant_override("separation", 8)
	_safe_area.add_child(_tr_box)
	_tr_box.anchor_left = 1.0
	_tr_box.anchor_top = 0.0
	_tr_box.anchor_right = 1.0
	_tr_box.anchor_bottom = 0.0
	_tr_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_tr_box.grow_vertical = Control.GROW_DIRECTION_END
	_tr_box.offset_right = 0.0
	_tr_box.offset_top = 0.0

	var tr_panel: PanelContainer = PanelContainer.new()
	tr_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_panel.add_theme_stylebox_override("panel", UIManager.make_panel_style(Color(0.03, 0.11, 0.11, 0.74), Color(0.98, 0.78, 0.22, 0.55), 12, 1))
	_tr_box.add_child(tr_panel)
	var tr_hb: HBoxContainer = HBoxContainer.new()
	tr_hb.add_theme_constant_override("separation", 12)
	tr_panel.add_child(tr_hb)
	_coins_lbl = UIManager.make_label("0 COINS", 20, UIManager.COL_GOLD)
	tr_hb.add_child(_coins_lbl)
	_relics_lbl = UIManager.make_label("0/0 RELICS", 15, UIManager.COL_TEAL)
	_relics_lbl.visible = false
	tr_hb.add_child(_relics_lbl)
	_fps_lbl = UIManager.make_label("60 FPS", 13, Color(0.65, 1.0, 0.72))
	tr_hb.add_child(_fps_lbl)

	var pause_btn: Button = Button.new()
	pause_btn.text = "||"
	pause_btn.custom_minimum_size = Vector2(52, 48)
	UIManager.style_button(pause_btn, Color(0.06, 0.18, 0.20, 0.88), Color.WHITE, 18)
	pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	_tr_box.add_child(pause_btn)

	# --- Transient TOP-CENTER stunt/buff banner ---
	var tc_vb: VBoxContainer = VBoxContainer.new()
	tc_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe_area.add_child(tc_vb)
	tc_vb.anchor_left = 0.5
	tc_vb.anchor_top = 0.0
	tc_vb.anchor_right = 0.5
	tc_vb.anchor_bottom = 0.0
	tc_vb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tc_vb.grow_vertical = Control.GROW_DIRECTION_END
	tc_vb.offset_top = 8.0
	_buff_lbl = UIManager.make_label("", 15, UIManager.COL_TEAL)
	_buff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tc_vb.add_child(_buff_lbl)
	_combo_lbl = UIManager.make_label("", 26, UIManager.COL_GOLD)
	_combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_lbl.visible = false
	tc_vb.add_child(_combo_lbl)

	# --- 3) BOTTOM-LEFT (anchor 0, 1): BRAKE + CALIBRATE (+ optional touch buttons) ---
	var bl_outer: VBoxContainer = VBoxContainer.new()
	bl_outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl_outer.add_theme_constant_override("separation", 8)
	_safe_area.add_child(bl_outer)
	bl_outer.anchor_left = 0.0
	bl_outer.anchor_top = 1.0
	bl_outer.anchor_right = 0.0
	bl_outer.anchor_bottom = 1.0
	bl_outer.grow_horizontal = Control.GROW_DIRECTION_END
	bl_outer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bl_outer.offset_left = 0.0
	bl_outer.offset_bottom = 0.0

	_touch_btns_box = HBoxContainer.new()
	_touch_btns_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_btns_box.add_theme_constant_override("separation", 10)
	bl_outer.add_child(_touch_btns_box)
	var btn_l: Button = Button.new()
	btn_l.text = "<"
	btn_l.custom_minimum_size = Vector2(76, 56)
	UIManager.style_button(btn_l, Color(0.05, 0.22, 0.24, 0.78), Color.WHITE, 24)
	btn_l.button_down.connect(func() -> void: InputManager.set_virtual_steer_left(true))
	btn_l.button_up.connect(func() -> void: InputManager.set_virtual_steer_left(false))
	_touch_btns_box.add_child(btn_l)
	var btn_r: Button = Button.new()
	btn_r.text = ">"
	btn_r.custom_minimum_size = Vector2(76, 56)
	UIManager.style_button(btn_r, Color(0.05, 0.22, 0.24, 0.78), Color.WHITE, 24)
	btn_r.button_down.connect(func() -> void: InputManager.set_virtual_steer_right(true))
	btn_r.button_up.connect(func() -> void: InputManager.set_virtual_steer_right(false))
	_touch_btns_box.add_child(btn_r)

	_bl_box = HBoxContainer.new()
	_bl_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bl_box.add_theme_constant_override("separation", 10)
	bl_outer.add_child(_bl_box)

	_brake_badge = PanelContainer.new()
	_brake_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brake_badge.custom_minimum_size = Vector2(96, 50)
	_brake_badge.add_theme_stylebox_override("panel", UIManager.make_panel_style(Color(0.06, 0.14, 0.16, 0.78), Color(0.75, 0.85, 0.86, 0.35), 12, 1))
	_bl_box.add_child(_brake_badge)
	_brake_lbl = UIManager.make_label("BRAKE", 15, Color(0.90, 0.94, 0.94, 0.88))
	_brake_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_brake_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_brake_badge.add_child(_brake_lbl)

	_cal_btn = Button.new()
	_cal_btn.text = "CALIBRATE"
	_cal_btn.custom_minimum_size = Vector2(114, 50)
	UIManager.style_button(_cal_btn, Color(0.06, 0.24, 0.28, 0.86), Color.WHITE, 13)
	_cal_btn.pressed.connect(func() -> void:
		InputManager.request_calibration()
		_cal_btn.text = "LEVEL..."
	)
	_bl_box.add_child(_cal_btn)

	# --- 4) BOTTOM-CENTER (anchor 0.5, 1): Compact live TILT TO STEER bar ---
	_bc_box = VBoxContainer.new()
	_bc_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bc_box.alignment = BoxContainer.ALIGNMENT_END
	_bc_box.add_theme_constant_override("separation", 4)
	_safe_area.add_child(_bc_box)
	_bc_box.anchor_left = 0.5
	_bc_box.anchor_top = 1.0
	_bc_box.anchor_right = 0.5
	_bc_box.anchor_bottom = 1.0
	_bc_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bc_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bc_box.offset_bottom = 0.0

	var tilt_hint: Label = UIManager.make_label("◄ TILT PHONE TO STEER ►", 12, Color(0.92, 0.96, 0.94, 0.82))
	tilt_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bc_box.add_child(tilt_hint)

	_steer_track = Panel.new()
	_steer_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steer_track.custom_minimum_size = Vector2(210, 14)
	var track_sb: StyleBoxFlat = StyleBoxFlat.new()
	track_sb.bg_color = Color(0.03, 0.11, 0.12, 0.78)
	track_sb.border_color = Color(0.75, 0.92, 0.88, 0.50)
	track_sb.set_border_width_all(1)
	track_sb.set_corner_radius_all(7)
	_steer_track.add_theme_stylebox_override("panel", track_sb)
	_bc_box.add_child(_steer_track)

	var center_tick: ColorRect = ColorRect.new()
	center_tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_tick.color = Color(1.0, 1.0, 1.0, 0.65)
	center_tick.position = Vector2(104, 1)
	center_tick.size = Vector2(2, 12)
	_steer_track.add_child(center_tick)

	_steer_needle = ColorRect.new()
	_steer_needle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steer_needle.color = UIManager.COL_TEAL
	_steer_needle.position = Vector2(96, 2)
	_steer_needle.size = Vector2(18, 10)
	_steer_track.add_child(_steer_needle)

	# --- 5) BOTTOM-RIGHT (anchor 1, 1): Speedometer (km/h) + Nitro bar + glowing BOOST ---
	_br_panel = PanelContainer.new()
	_br_panel.add_theme_stylebox_override("panel", UIManager.make_panel_style(Color(0.03, 0.11, 0.12, 0.82), Color(0.24, 0.84, 0.96, 0.60), 14, 1))
	_safe_area.add_child(_br_panel)
	_br_panel.anchor_left = 1.0
	_br_panel.anchor_top = 1.0
	_br_panel.anchor_right = 1.0
	_br_panel.anchor_bottom = 1.0
	_br_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_br_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_br_panel.offset_right = 0.0
	_br_panel.offset_bottom = 0.0

	var br_hb: HBoxContainer = HBoxContainer.new()
	br_hb.add_theme_constant_override("separation", 12)
	_br_panel.add_child(br_hb)

	_nitro_btn = Button.new()
	_nitro_btn.text = "BOOST"
	_nitro_btn.custom_minimum_size = Vector2(88, 52)
	UIManager.style_button(_nitro_btn, Color(0.06, 0.56, 0.82), Color.WHITE, 16)
	_nitro_btn.pressed.connect(func() -> void:
		InputManager.trigger_nitro()
		nitro_button_pressed.emit()
	)
	br_hb.add_child(_nitro_btn)

	var spd_vb: VBoxContainer = VBoxContainer.new()
	spd_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spd_vb.add_theme_constant_override("separation", 3)
	br_hb.add_child(spd_vb)
	_speed_lbl = UIManager.make_label("0 km/h", 26, Color.WHITE)
	_speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	spd_vb.add_child(_speed_lbl)
	_nitro_bar = ProgressBar.new()
	_nitro_bar.custom_minimum_size = Vector2(138, 12)
	_nitro_bar.show_percentage = false
	spd_vb.add_child(_nitro_bar)

## Exposed helper for automated 2400x1080 wide-screen layout verification in TestScene.tscn.
func get_corner_nodes() -> Dictionary:
	return {
		"top_left": _tl_panel,
		"top_right": _tr_box,
		"bottom_left": _bl_box,
		"bottom_center": _bc_box,
		"bottom_right": _br_panel,
	}

func refresh_control_visibility() -> void:
	var mode: int = int(SaveManager.get_setting("control_mode", GameConstants.ControlMode.MOTION_SENSOR))
	_touch_btns_box.visible = (mode == GameConstants.ControlMode.TOUCH_BUTTONS)
	_cal_btn.visible = (mode == GameConstants.ControlMode.MOTION_SENSOR)
	_fps_lbl.visible = bool(SaveManager.get_setting("show_fps", false))

func _on_near_miss(combo: int, bonus: int) -> void:
	_combo_lbl.text = "STUNT x%d  +%d" % [combo, bonus]
	_combo_lbl.visible = true
	_combo_popup_timer = 1.35

func _on_calibrated(_val: float) -> void:
	if _cal_btn != null:
		_cal_btn.text = "OK!"
		_cal_flash_timer = 0.9

func update_hud(delta: float, droplet_amount: float) -> void:
	_shader_t += delta
	var is_storm: bool = (GameState.current_weather == GameConstants.TimeOfDay.RAINFOREST_STORM)
	var show_mist: bool = (is_storm and droplet_amount > 0.08) or droplet_amount > 0.38
	_droplet_rect.visible = show_mist
	if show_mist:
		_droplet_mat.set_shader_parameter("droplet_amount", droplet_amount)
		_droplet_mat.set_shader_parameter("anim_time", _shader_t)
	else:
		_droplet_mat.set_shader_parameter("droplet_amount", 0.0)

	var steer_n: float = clampf(InputManager.steer_value, -1.0, 1.0)
	_steer_needle.position.x = 96.0 + steer_n * 92.0
	_steer_needle.color = UIManager.COL_GOLD if absf(steer_n) > 0.65 else UIManager.COL_TEAL

	var brk: bool = InputManager.is_braking()
	if brk != _last_braking:
		_last_braking = brk
		_brake_lbl.add_theme_color_override("font_color", UIManager.COL_CORAL if brk else Color(0.90, 0.94, 0.94, 0.88))

	if _cal_flash_timer > 0.0:
		_cal_flash_timer -= delta
		if _cal_flash_timer <= 0.0 and _cal_btn != null:
			_cal_btn.text = "CALIBRATE"

	var spd: int = int(round(GameState.run_speed_kmh))
	if spd != _last_speed_int:
		_last_speed_int = spd
		_speed_lbl.text = "%d km/h" % spd

	var dist: int = int(GameState.run_distance)
	if dist != _last_dist_int:
		_last_dist_int = dist
		if GameState.mode == GameConstants.GameMode.EXPEDITION:
			_dist_lbl.text = "%d / %d m" % [dist, int(GameState.stage_target_distance)]
		else:
			_dist_lbl.text = "%d m" % dist

	if GameState.run_coins != _last_coins_int:
		_last_coins_int = GameState.run_coins
		_coins_lbl.text = "%d COINS" % _last_coins_int

	var show_relics: bool = (GameState.mode == GameConstants.GameMode.EXPEDITION)
	_relics_lbl.visible = show_relics
	if show_relics and GameState.run_relics != _last_relics_int:
		_last_relics_int = GameState.run_relics
		_relics_lbl.text = "%d/%d RELICS" % [_last_relics_int, GameState.stage_target_relics]

	if GameState.current_biome != _last_biome:
		_last_biome = GameState.current_biome
		_biome_lbl.text = str(BiomeManager.get_biome_params(_last_biome)["name"]).to_upper()

	if GameState.run_hull != _last_hull:
		_last_hull = GameState.run_hull
		_hull_bar.max_value = float(maxi(1, GameState.run_hull_max))
		_hull_bar.value = float(_last_hull)

	var nitro_i: int = int(GameState.run_nitro)
	if nitro_i != _last_nitro_int:
		_last_nitro_int = nitro_i
		_nitro_bar.max_value = GameState.run_nitro_max
		_nitro_bar.value = GameState.run_nitro
		_nitro_btn.disabled = (GameState.run_nitro < GameConstants.NITRO_MIN_ACTIVATE)

	if _fps_lbl.visible:
		var fps_i: int = int(round(GraphicsManager.fps_display))
		var sc_pct: int = int(round(GraphicsManager.drs_scale * 100.0))
		if fps_i != _last_fps_int or sc_pct != _last_scale_pct:
			_last_fps_int = fps_i
			_last_scale_pct = sc_pct
			_fps_lbl.text = "%d FPS (%d%%)" % [fps_i, sc_pct]

	if _combo_popup_timer > 0.0:
		_combo_popup_timer -= delta
		if _combo_popup_timer <= 0.0:
			_combo_lbl.visible = false

	var mult_key: int = GameState.run_multiplier * 100 + (1 if GameState.run_shield_timer > 0.0 else 0) * 10 + (1 if GameState.run_magnet_timer > 0.0 else 0)
	if mult_key != _last_mult:
		_last_mult = mult_key
		var parts: PackedStringArray = PackedStringArray()
		if GameState.run_multiplier > 1:
			parts.append("%dx SCORE" % GameState.run_multiplier)
		if GameState.run_shield_timer > 0.0:
			parts.append("SHIELD")
		if GameState.run_magnet_timer > 0.0:
			parts.append("MAGNET")
		_buff_lbl.text = "   •   ".join(parts)
