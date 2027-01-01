class_name SettingsController
extends PanelContainer
## Settings overlay: Graphics Tier (120 FPS Auto/Ultra/High/Medium/Low), DRS, FPS counter,
## Motion vs Touch Buttons, Tilt Sensitivity/Deadzone, Calibration, Audio sliders,
## Haptics, Privacy Policy link, GDPR Privacy Options, and Restore Purchases.

signal closed

var _quality_opt: OptionButton
var _control_opt: OptionButton
var _fps_chk: CheckBox
var _drs_chk: CheckBox
var _haptic_chk: CheckBox
var _invert_tilt_chk: CheckBox
var _sens_slider: HSlider
var _dead_slider: HSlider
var _master_slider: HSlider
var _music_slider: HSlider
var _sfx_slider: HSlider
var _status_lbl: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_stylebox_override("panel", UIManager.make_panel_style(UIManager.COL_BG_CARD, UIManager.COL_TEAL, 18, 2))
	custom_minimum_size = Vector2(680, 480)
	_build_ui()
	_load_values()
	visible = false

func _build_ui() -> void:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)

	var header: HBoxContainer = HBoxContainer.new()
	vb.add_child(header)
	header.add_child(UIManager.make_label("SETTINGS", 28, UIManager.COL_GOLD))
	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp)
	var close_btn: Button = Button.new()
	close_btn.text = "CLOSE"
	UIManager.style_button(close_btn, UIManager.COL_CORAL, Color.WHITE, 16)
	close_btn.pressed.connect(func() -> void:
		visible = false
		closed.emit()
	)
	header.add_child(close_btn)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	var list: VBoxContainer = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)

	# Graphics Quality
	var q_row: HBoxContainer = _row(list, "Graphics Preset (120 FPS Scaler)")
	_quality_opt = OptionButton.new()
	_quality_opt.add_item("Auto-Detect", -1)
	_quality_opt.add_item("Low / Battery Saver", GameConstants.GraphicsTier.LOW)
	_quality_opt.add_item("Medium (60 FPS)", GameConstants.GraphicsTier.MEDIUM)
	_quality_opt.add_item("High (60-90 FPS)", GameConstants.GraphicsTier.HIGH)
	_quality_opt.add_item("Ultra (120 FPS)", GameConstants.GraphicsTier.ULTRA)
	_quality_opt.item_selected.connect(func(idx: int) -> void:
		var tier_id: int = _quality_opt.get_item_id(idx)
		if tier_id == -1:
			SaveManager.set_setting("graphics_tier", -1)
			GraphicsManager.apply_tier(GraphicsManager.auto_select_tier(), false)
		else:
			GraphicsManager.apply_tier(tier_id, true)
		_status_lbl.text = "Active Preset: %s" % GraphicsManager.get_tier_name(GraphicsManager.current_tier)
	)
	q_row.add_child(_quality_opt)

	_fps_chk = CheckBox.new()
	_fps_chk.text = "Show Live FPS & Resolution Monitor"
	_fps_chk.toggled.connect(func(on: bool) -> void: SaveManager.set_setting("show_fps", on))
	list.add_child(_fps_chk)

	_drs_chk = CheckBox.new()
	_drs_chk.text = "Dynamic Resolution Scaling (Thermal Protection)"
	_drs_chk.toggled.connect(func(on: bool) -> void: SaveManager.set_setting("dynamic_resolution", on))
	list.add_child(_drs_chk)

	# Steering controls
	var c_row: HBoxContainer = _row(list, "Steering Mode")
	_control_opt = OptionButton.new()
	_control_opt.add_item("Motion Sensors (Gyro + Accel)", GameConstants.ControlMode.MOTION_SENSOR)
	_control_opt.add_item("On-Screen Touch Buttons", GameConstants.ControlMode.TOUCH_BUTTONS)
	_control_opt.item_selected.connect(func(idx: int) -> void:
		SaveManager.set_setting("control_mode", _control_opt.get_item_id(idx))
	)
	c_row.add_child(_control_opt)

	_sens_slider = _slider_row(list, "Tilt Sensitivity", 0.5, 2.5, 0.05, func(v: float) -> void:
		SaveManager.set_setting("tilt_sensitivity", v)
	)
	_dead_slider = _slider_row(list, "Tilt Deadzone", 0.0, 0.25, 0.01, func(v: float) -> void:
		SaveManager.set_setting("tilt_deadzone", v)
	)

	_invert_tilt_chk = CheckBox.new()
	_invert_tilt_chk.text = "Invert Left/Right Tilt Steering"
	_invert_tilt_chk.toggled.connect(func(on: bool) -> void: SaveManager.set_setting("invert_tilt", on))
	list.add_child(_invert_tilt_chk)

	var cal_btn: Button = Button.new()
	cal_btn.text = "Calibrate Neutral Tilt Angle"
	UIManager.style_button(cal_btn, Color(0.11, 0.42, 0.52), Color.WHITE, 16)
	cal_btn.pressed.connect(func() -> void:
		InputManager.request_calibration()
		_status_lbl.text = "Hold phone comfortably — calibrating tilt..."
	)
	list.add_child(cal_btn)

	# Audio & Haptics
	_master_slider = _slider_row(list, "Master Volume", 0.0, 1.0, 0.05, func(v: float) -> void:
		SaveManager.set_setting("master_volume", v)
		AudioManager.refresh_volumes()
	)
	_music_slider = _slider_row(list, "Music Volume", 0.0, 1.0, 0.05, func(v: float) -> void:
		SaveManager.set_setting("music_volume", v)
		AudioManager.refresh_volumes()
	)
	_sfx_slider = _slider_row(list, "SFX & Engine Volume", 0.0, 1.0, 0.05, func(v: float) -> void:
		SaveManager.set_setting("sfx_volume", v)
		AudioManager.refresh_volumes()
	)

	_haptic_chk = CheckBox.new()
	_haptic_chk.text = "Android Haptic Vibration Feedback"
	_haptic_chk.toggled.connect(func(on: bool) -> void: SaveManager.set_setting("haptics_enabled", on))
	list.add_child(_haptic_chk)

	# Legal & Store Compliance
	var legal_hb: HBoxContainer = HBoxContainer.new()
	legal_hb.add_theme_constant_override("separation", 10)
	list.add_child(legal_hb)

	var priv_btn: Button = Button.new()
	priv_btn.text = "Privacy Policy"
	UIManager.style_button(priv_btn, Color(0.12, 0.30, 0.30), Color.WHITE, 15)
	priv_btn.pressed.connect(func() -> void: MonetizationManager.open_privacy_policy())
	legal_hb.add_child(priv_btn)

	var gdpr_btn: Button = Button.new()
	gdpr_btn.text = "Ad Privacy (UMP)"
	UIManager.style_button(gdpr_btn, Color(0.12, 0.30, 0.30), Color.WHITE, 15)
	gdpr_btn.pressed.connect(func() -> void: MonetizationManager.open_privacy_options())
	legal_hb.add_child(gdpr_btn)

	var rest_btn: Button = Button.new()
	rest_btn.text = "Restore Purchases"
	UIManager.style_button(rest_btn, Color(0.18, 0.44, 0.34), Color.WHITE, 15)
	rest_btn.pressed.connect(func() -> void:
		MonetizationManager.restore_purchases()
		_status_lbl.text = "Checked Play Store entitlements."
	)
	legal_hb.add_child(rest_btn)

	_status_lbl = UIManager.make_label("", 14, UIManager.COL_TEAL)
	vb.add_child(_status_lbl)

func _row(parent: Node, title: String) -> HBoxContainer:
	var hb: HBoxContainer = HBoxContainer.new()
	parent.add_child(hb)
	var lbl: Label = UIManager.make_label(title, 17, UIManager.COL_TEXT)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(lbl)
	return hb

func _slider_row(parent: Node, title: String, min_v: float, max_v: float, step_v: float, cb: Callable) -> HSlider:
	var hb: HBoxContainer = _row(parent, title)
	var s: HSlider = HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step_v
	s.custom_minimum_size = Vector2(220, 24)
	s.value_changed.connect(cb)
	hb.add_child(s)
	return s

func _load_values() -> void:
	var saved_tier: int = int(SaveManager.get_setting("graphics_tier", -1))
	for i: int in range(_quality_opt.item_count):
		if _quality_opt.get_item_id(i) == saved_tier:
			_quality_opt.select(i)
			break
	var cm: int = int(SaveManager.get_setting("control_mode", GameConstants.ControlMode.MOTION_SENSOR))
	for i: int in range(_control_opt.item_count):
		if _control_opt.get_item_id(i) == cm:
			_control_opt.select(i)
			break
	_fps_chk.button_pressed = bool(SaveManager.get_setting("show_fps", false))
	_drs_chk.button_pressed = bool(SaveManager.get_setting("dynamic_resolution", true))
	_haptic_chk.button_pressed = bool(SaveManager.get_setting("haptics_enabled", true))
	_sens_slider.value = float(SaveManager.get_setting("tilt_sensitivity", 1.25))
	_dead_slider.value = float(SaveManager.get_setting("tilt_deadzone", 0.04))
	_invert_tilt_chk.button_pressed = bool(SaveManager.get_setting("invert_tilt", false))
	_master_slider.value = float(SaveManager.get_setting("master_volume", 0.85))
	_music_slider.value = float(SaveManager.get_setting("music_volume", 0.65))
	_sfx_slider.value = float(SaveManager.get_setting("sfx_volume", 0.85))
	_status_lbl.text = "GPU: %s | RAM: %d MB | Active: %s" % [
		GraphicsManager.renderer_name,
		GraphicsManager.detected_ram_mb,
		GraphicsManager.get_tier_name(GraphicsManager.current_tier)
	]

func open() -> void:
	_load_values()
	visible = true
