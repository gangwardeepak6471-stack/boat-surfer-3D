class_name HUDController
extends Control
## Zero-GC In-Game HUD using cached string updates (labels mutate ONLY when integer values change).
## Displays speedometer, distance, coins, relics, hull bars, nitro bar, multiplier, combo popup,
## optional FPS monitor + DRS scale, droplet shader overlay, and optional steering buttons.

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
var _nitro_bar: ProgressBar
var _nitro_btn: Button
var _hull_bar: ProgressBar
var _droplet_rect: ColorRect
var _droplet_mat: ShaderMaterial
var _touch_btns_box: HBoxContainer
var _touch_hint_lbl: Label
var _margin: MarginContainer

# Cached primitives to avoid per-frame string allocations!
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
var _combo_popup_timer: float = 0.0
var _shader_t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_hud()
	GameState.near_miss_triggered.connect(_on_near_miss)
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

	# --- Top Bar ---
	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hb.add_theme_constant_override("separation", 12)
	root_vb.add_child(top_hb)

	var left_panel: PanelContainer = PanelContainer.new()
	left_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_panel.add_theme_stylebox_override("panel", UIManager.make_panel_style(UIManager.COL_BG_GLASS, Color(0.18, 0.85, 0.78, 0.4), 12, 1))
	top_hb.add_child(left_panel)
	var lp_vb: VBoxContainer = VBoxContainer.new()
	left_panel.add_child(lp_vb)
	_dist_lbl = UIManager.make_label("0 m", 24, Color.WHITE)
	lp_vb.add_child(_dist_lbl)
	_biome_lbl = UIManager.make_label("Jungle Tributary", 13, UIManager.COL_TEAL)
	lp_vb.add_child(_biome_lbl)

	var mid_spacer: Control = Control.new()
	mid_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(mid_spacer)

	var stats_panel: PanelContainer = PanelContainer.new()
	stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_panel.add_theme_stylebox_override("panel", UIManager.make_panel_style(UIManager.COL_BG_GLASS, Color(0.98, 0.78, 0.22, 0.45), 12, 1))
	top_hb.add_child(stats_panel)
	var sp_hb: HBoxContainer = HBoxContainer.new()
	sp_hb.add_theme_constant_override("separation", 16)
	stats_panel.add_child(sp_hb)
	_coins_lbl = UIManager.make_label("0 COINS", 20, UIManager.COL_GOLD)
	sp_hb.add_child(_coins_lbl)
	_relics_lbl = UIManager.make_label("0/0 RELICS", 18, UIManager.COL_TEAL)
	_relics_lbl.visible = false
	sp_hb.add_child(_relics_lbl)
	_fps_lbl = UIManager.make_label("60 FPS", 15, Color(0.55, 1.0, 0.65))
	sp_hb.add_child(_fps_lbl)

	var pause_btn: Button = Button.new()
	pause_btn.text = "II"
	pause_btn.custom_minimum_size = Vector2(54, 48)
	UIManager.style_button(pause_btn, Color(0.08, 0.22, 0.22, 0.9), Color.WHITE, 20)
	pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	top_hb.add_child(pause_btn)

	# --- Active Buffs & Combo Popup ---
	_buff_lbl = UIManager.make_label("", 17, UIManager.COL_TEAL)
	_buff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_vb.add_child(_buff_lbl)

	_combo_lbl = UIManager.make_label("", 28, UIManager.COL_GOLD)
	_combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_lbl.visible = false
	root_vb.add_child(_combo_lbl)

	var body_spacer: Control = Control.new()
	body_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(body_spacer)

	# Subtle split-touch hint line
	_touch_hint_lbl = UIManager.make_label("LEFT: BRAKE / REVERSE          |          RIGHT: THROTTLE  (2x TAP: NITRO)", 13, Color(0.88, 0.98, 0.96, 0.58))
	_touch_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_vb.add_child(_touch_hint_lbl)

	# Optional on-screen steering buttons (enabled in Settings -> Touch Buttons)
	_touch_btns_box = HBoxContainer.new()
	_touch_btns_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_btns_box.add_theme_constant_override("separation", 18)
	root_vb.add_child(_touch_btns_box)

	var btn_l: Button = Button.new()
	btn_l.text = "<"
	btn_l.custom_minimum_size = Vector2(92, 74)
	UIManager.style_button(btn_l, Color(0.06, 0.25, 0.24, 0.72), Color.WHITE, 30)
	btn_l.button_down.connect(func() -> void: InputManager.set_virtual_steer_left(true))
	btn_l.button_up.connect(func() -> void: InputManager.set_virtual_steer_left(false))
	_touch_btns_box.add_child(btn_l)

	var btn_r: Button = Button.new()
	btn_r.text = ">"
	btn_r.custom_minimum_size = Vector2(92, 74)
	UIManager.style_button(btn_r, Color(0.06, 0.25, 0.24, 0.72), Color.WHITE, 30)
	btn_r.button_down.connect(func() -> void: InputManager.set_virtual_steer_right(true))
	btn_r.button_up.connect(func() -> void: InputManager.set_virtual_steer_right(false))
	_touch_btns_box.add_child(btn_r)

	# --- Bottom Bar (Hull, Speedometer, Nitro) ---
	var bot_hb: HBoxContainer = HBoxContainer.new()
	bot_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_hb.add_theme_constant_override("separation", 16)
	root_vb.add_child(bot_hb)

	var hull_box: PanelContainer = PanelContainer.new()
	hull_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hull_box.add_theme_stylebox_override("panel", UIManager.make_panel_style(UIManager.COL_BG_GLASS, Color(0.98, 0.36, 0.22, 0.45), 12, 1))
	bot_hb.add_child(hull_box)
	var hv: VBoxContainer = VBoxContainer.new()
	hull_box.add_child(hv)
	hv.add_child(UIManager.make_label("HULL", 12, UIManager.COL_MUTED))
	_hull_bar = ProgressBar.new()
	_hull_bar.custom_minimum_size = Vector2(150, 16)
	_hull_bar.show_percentage = false
	hv.add_child(_hull_bar)

	var bot_spacer: Control = Control.new()
	bot_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_hb.add_child(bot_spacer)

	var speed_box: PanelContainer = PanelContainer.new()
	speed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_box.add_theme_stylebox_override("panel", UIManager.make_panel_style(UIManager.COL_BG_GLASS, Color(0.14, 0.86, 0.78, 0.5), 14, 1))
	bot_hb.add_child(speed_box)
	_speed_lbl = UIManager.make_label("0 km/h", 32, Color.WHITE)
	speed_box.add_child(_speed_lbl)

	var nitro_box: PanelContainer = PanelContainer.new()
	nitro_box.add_theme_stylebox_override("panel", UIManager.make_panel_style(UIManager.COL_BG_GLASS, Color(0.18, 0.88, 1.0, 0.55), 12, 1))
	bot_hb.add_child(nitro_box)
	var nv: HBoxContainer = HBoxContainer.new()
	nv.add_theme_constant_override("separation", 10)
	nitro_box.add_child(nv)
	var nb_v: VBoxContainer = VBoxContainer.new()
	nv.add_child(nb_v)
	nb_v.add_child(UIManager.make_label("NITRO", 12, UIManager.COL_TEAL))
	_nitro_bar = ProgressBar.new()
	_nitro_bar.custom_minimum_size = Vector2(150, 16)
	_nitro_bar.show_percentage = false
	nb_v.add_child(_nitro_bar)
	_nitro_btn = Button.new()
	_nitro_btn.text = "BOOST"
	UIManager.style_button(_nitro_btn, Color(0.08, 0.62, 0.86), Color.WHITE, 16)
	_nitro_btn.pressed.connect(func() -> void:
		InputManager.trigger_nitro()
		nitro_button_pressed.emit()
	)
	nv.add_child(_nitro_btn)

func refresh_control_visibility() -> void:
	var mode: int = int(SaveManager.get_setting("control_mode", GameConstants.ControlMode.MOTION_SENSOR))
	_touch_btns_box.visible = (mode == GameConstants.ControlMode.TOUCH_BUTTONS)
	_fps_lbl.visible = bool(SaveManager.get_setting("show_fps", false))

func _on_near_miss(combo: int, bonus: int) -> void:
	_combo_lbl.text = "STUNT x%d  +%d" % [combo, bonus]
	_combo_lbl.visible = true
	_combo_popup_timer = 1.35

func update_hud(delta: float, droplet_amount: float) -> void:
	_shader_t += delta
	_droplet_mat.set_shader_parameter("droplet_amount", droplet_amount)
	_droplet_mat.set_shader_parameter("anim_time", _shader_t)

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

	# Active buff string updated only when changed significantly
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

	if GameState.run_distance > 120.0 and _touch_hint_lbl.visible:
		_touch_hint_lbl.visible = false
