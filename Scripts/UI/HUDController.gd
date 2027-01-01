class_name HUDController
extends Control
## Clean corner-anchored landscape HUD keeping the center winding river view 100% open.
## Top-Left: Distance, Biome, compact Hull bar
## Top-Right: Coins, (Relics / FPS), Pause
## Bottom-Left: Subtle Brake indicator, one-tap Recalibrate Tilt button (+ optional Touch buttons)
## Bottom-Center: Ultra-slim live tilt-steering needle/bar
## Bottom-Right: Speed (km/h), Nitro bar, Boost button
## Zero-GC cached string formatting: labels mutate ONLY when integer values change.

signal pause_pressed
signal nitro_button_pressed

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
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_hud()
	GameState.near_miss_triggered.connect(_on_near_miss)
	InputManager.calibration_completed.connect(_on_calibrated)
	refresh_control_visibility()

func _build_hud() -> void:
	# Screen-edge water droplet overlay
	_droplet_rect = ColorRect.new()
	_droplet_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_droplet_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_droplet_mat = ShaderMaterial.new()
	_droplet_mat.shader = load("res://Shaders/screen_droplets.gdshader") as Shader
	_droplet_rect.material = _droplet_mat
	add_child(_droplet_rect)

	_margin = MarginContainer.new()
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_margin)
	UIManager.apply_safe_area_margins(_margin, 14)

	var root_vb: VBoxContainer = VBoxContainer.new()
	root_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margin.add_child(root_vb)

	# --- TOP BAR (Left: Dist/Biome/Hull | Right: Coins/Relics/FPS/Pause) ---
	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hb.add_theme_constant_override("separation", 10)
	root_vb.add_child(top_hb)

	var tl_panel: PanelContainer = PanelContainer.new()
	tl_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_panel.add_theme_stylebox_override("panel", UIManager.make_panel_style(Color(0.02, 0.12, 0.13, 0.72), Color(0.18, 0.88, 0.82, 0.45), 12, 1))
	top_hb.add_child(tl_panel)
	var tl_vb: VBoxContainer = VBoxContainer.new()
	tl_vb.add_theme_constant_override("separation", 2)
	tl_panel.add_child(tl_vb)
	var tl_row: HBoxContainer = HBoxContainer.new()
	tl_row.add_theme_constant_override("separation", 10)
	tl_vb.add_child(tl_row)
	_dist_lbl = UIManager.make_label("0 m", 22, Color.WHITE)
	tl_row.add_child(_dist_lbl)
	_biome_lbl = UIManager.make_label("Jungle Tributary", 12, UIManager.COL_TEAL)
	tl_row.add_child(_biome_lbl)
	_hull_bar = ProgressBar.new()
	_hull_bar.custom_minimum_size = Vector2(140, 10)
	_hull_bar.show_percentage = false
	tl_vb.add_child(_hull_bar)

	var top_sp: Control = Control.new()
	top_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(top_sp)

	var tr_panel: PanelContainer = PanelContainer.new()
	tr_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_panel.add_theme_stylebox_override("panel", UIManager.make_panel_style(Color(0.02, 0.12, 0.13, 0.72), Color(0.98, 0.78, 0.22, 0.50), 12, 1))
	top_hb.add_child(tr_panel)
	var tr_hb: HBoxContainer = HBoxContainer.new()
	tr_hb.add_theme_constant_override("separation", 12)
	tr_panel.add_child(tr_hb)
	_coins_lbl = UIManager.make_label("0 COINS", 18, UIManager.COL_GOLD)
	tr_hb.add_child(_coins_lbl)
	_relics_lbl = UIManager.make_label("0/0 RELICS", 15, UIManager.COL_TEAL)
	_relics_lbl.visible = false
	tr_hb.add_child(_relics_lbl)
	_fps_lbl = UIManager.make_label("60 FPS", 13, Color(0.55, 1.0, 0.65))
	tr_hb.add_child(_fps_lbl)

	var pause_btn: Button = Button.new()
	pause_btn.text = "||"
	pause_btn.custom_minimum_size = Vector2(48, 44)
	UIManager.style_button(pause_btn, Color(0.04, 0.20, 0.22, 0.88), Color.WHITE, 18)
	pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	top_hb.add_child(pause_btn)

	# --- Transient top-center stunt/buff readout (invisible when idle so view stays wide open) ---
	_buff_lbl = UIManager.make_label("", 15, UIManager.COL_TEAL)
	_buff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_vb.add_child(_buff_lbl)

	_combo_lbl = UIManager.make_label("", 26, UIManager.COL_GOLD)
	_combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_lbl.visible = false
	root_vb.add_child(_combo_lbl)

	var center_gap: Control = Control.new()
	center_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(center_gap)

	# Optional on-screen steering buttons (visible only in Touch Buttons mode)
	_touch_btns_box = HBoxContainer.new()
	_touch_btns_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_btns_box.add_theme_constant_override("separation", 12)
	root_vb.add_child(_touch_btns_box)

	var btn_l: Button = Button.new()
	btn_l.text = "<"
	btn_l.custom_minimum_size = Vector2(82, 62)
	UIManager.style_button(btn_l, Color(0.04, 0.24, 0.26, 0.72), Color.WHITE, 26)
	btn_l.button_down.connect(func() -> void: InputManager.set_virtual_steer_left(true))
	btn_l.button_up.connect(func() -> void: InputManager.set_virtual_steer_left(false))
	_touch_btns_box.add_child(btn_l)

	var btn_r: Button = Button.new()
	btn_r.text = ">"
	btn_r.custom_minimum_size = Vector2(82, 62)
	UIManager.style_button(btn_r, Color(0.04, 0.24, 0.26, 0.72), Color.WHITE, 26)
	btn_r.button_down.connect(func() -> void: InputManager.set_virtual_steer_right(true))
	btn_r.button_up.connect(func() -> void: InputManager.set_virtual_steer_right(false))
	_touch_btns_box.add_child(btn_r)

	# --- BOTTOM BAR (Left: Brake + Recalibrate | Center: Slim Tilt Needle | Right: Speed + Nitro) ---
	var bot_hb: HBoxContainer = HBoxContainer.new()
	bot_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_hb.add_theme_constant_override("separation", 14)
	root_vb.add_child(bot_hb)

	# Bottom-Left corner
	var bl_hb: HBoxContainer = HBoxContainer.new()
	bl_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl_hb.add_theme_constant_override("separation", 8)
	bot_hb.add_child(bl_hb)

	_brake_badge = PanelContainer.new()
	_brake_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brake_badge.add_theme_stylebox_override("panel", UIManager.make_panel_style(Color(0.08, 0.14, 0.16, 0.62), Color(0.98, 0.40, 0.24, 0.35), 10, 1))
	bl_hb.add_child(_brake_badge)
	_brake_lbl = UIManager.make_label("BRAKE", 12, Color(0.86, 0.92, 0.92, 0.72))
	_brake_badge.add_child(_brake_lbl)

	_cal_btn = Button.new()
	_cal_btn.text = "CALIBRATE"
	_cal_btn.custom_minimum_size = Vector2(96, 40)
	UIManager.style_button(_cal_btn, Color(0.06, 0.30, 0.36, 0.85), Color.WHITE, 12)
	_cal_btn.pressed.connect(func() -> void:
		InputManager.request_calibration()
		_cal_btn.text = "LEVEL..."
	)
	bl_hb.add_child(_cal_btn)

	var bl_sp: Control = Control.new()
	bl_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_hb.add_child(bl_sp)

	# Bottom-Center slim live steering needle bar (shows real-time Android tilt response!)
	var steer_vb: VBoxContainer = VBoxContainer.new()
	steer_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	steer_vb.alignment = BoxContainer.ALIGNMENT_END
	bot_hb.add_child(steer_vb)
	_steer_track = Panel.new()
	_steer_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steer_track.custom_minimum_size = Vector2(180, 10)
	var track_sb: StyleBoxFlat = StyleBoxFlat.new()
	track_sb.bg_color = Color(0.02, 0.10, 0.12, 0.68)
	track_sb.border_color = Color(0.28, 0.92, 0.88, 0.45)
	track_sb.set_border_width_all(1)
	track_sb.set_corner_radius_all(5)
	_steer_track.add_theme_stylebox_override("panel", track_sb)
	steer_vb.add_child(_steer_track)

	var center_tick: ColorRect = ColorRect.new()
	center_tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_tick.color = Color(1.0, 1.0, 1.0, 0.42)
	center_tick.position = Vector2(89, 1)
	center_tick.size = Vector2(2, 8)
	_steer_track.add_child(center_tick)

	_steer_needle = ColorRect.new()
	_steer_needle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steer_needle.color = UIManager.COL_TEAL
	_steer_needle.position = Vector2(82, 1)
	_steer_needle.size = Vector2(16, 8)
	_steer_track.add_child(_steer_needle)

	var br_sp: Control = Control.new()
	br_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	br_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_hb.add_child(br_sp)

	# Bottom-Right corner: Speedometer + Nitro bar + Boost button
	var br_panel: PanelContainer = PanelContainer.new()
	br_panel.add_theme_stylebox_override("panel", UIManager.make_panel_style(Color(0.02, 0.12, 0.13, 0.78), Color(0.14, 0.88, 0.96, 0.55), 14, 1))
	bot_hb.add_child(br_panel)
	var br_hb: HBoxContainer = HBoxContainer.new()
	br_hb.add_theme_constant_override("separation", 12)
	br_panel.add_child(br_hb)

	var spd_vb: VBoxContainer = VBoxContainer.new()
	spd_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spd_vb.add_theme_constant_override("separation", 2)
	br_hb.add_child(spd_vb)
	_speed_lbl = UIManager.make_label("0 km/h", 24, Color.WHITE)
	spd_vb.add_child(_speed_lbl)
	_nitro_bar = ProgressBar.new()
	_nitro_bar.custom_minimum_size = Vector2(130, 10)
	_nitro_bar.show_percentage = false
	spd_vb.add_child(_nitro_bar)

	_nitro_btn = Button.new()
	_nitro_btn.text = "BOOST"
	_nitro_btn.custom_minimum_size = Vector2(76, 44)
	UIManager.style_button(_nitro_btn, Color(0.08, 0.62, 0.88), Color.WHITE, 15)
	_nitro_btn.pressed.connect(func() -> void:
		InputManager.trigger_nitro()
		nitro_button_pressed.emit()
	)
	br_hb.add_child(_nitro_btn)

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
	_droplet_mat.set_shader_parameter("droplet_amount", droplet_amount)
	_droplet_mat.set_shader_parameter("anim_time", _shader_t)

	# Update live bottom-center steering needle (zero heap allocations!)
	var steer_n: float = clampf(InputManager.steer_value, -1.0, 1.0)
	_steer_needle.position.x = 82.0 + steer_n * 76.0
	_steer_needle.color = UIManager.COL_GOLD if absf(steer_n) > 0.65 else UIManager.COL_TEAL

	var brk: bool = InputManager.is_braking()
	if brk != _last_braking:
		_last_braking = brk
		_brake_lbl.add_theme_color_override("font_color", UIManager.COL_CORAL if brk else Color(0.86, 0.92, 0.92, 0.68))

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
		_biome_lbl.text = str(BiomeManager.get_biome_params(_last_biome)["name"])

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
