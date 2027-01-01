extends Node3D
## Main Menu with live animated 3D Amazon river background, cruising boat in autopilot,
## Expedition stage selector, Daily Rewards/Missions, Play Games buttons, and Settings overlay.

var _wave_field: WaveField
var _env_ctrl: EnvironmentController
var _boat: BoatController
var _streamer: WorldStreamer
var _camera: FollowCamera
var _settings_panel: SettingsController
var _daily_panel: DailyRewardsUI
var _expedition_panel: PanelContainer
var _coins_lbl: Label
var _best_lbl: Label
var _remove_ads_btn: Button

func _ready() -> void:
	GameState.set_phase(GameConstants.RunPhase.MENU)
	_setup_live_world()
	_build_ui()
	SaveManager.save_changed.connect(_refresh_top_bar)
	_refresh_top_bar()

func _setup_live_world() -> void:
	_wave_field = WaveField.new()
	_env_ctrl = EnvironmentController.new()
	add_child(_env_ctrl)

	_boat = BoatController.new()
	_boat.wave_field = _wave_field
	_boat.autopilot_enabled = true
	add_child(_boat)
	_boat.reset_for_run(Vector3(0.0, 0.8, 0.0))

	_streamer = WorldStreamer.new()
	add_child(_streamer)
	_streamer.setup(_wave_field, _boat)

	_camera = FollowCamera.new()
	_camera.menu_mode = true
	_camera.target = _boat
	_camera.current = true
	add_child(_camera)

func _build_ui() -> void:
	var canvas: CanvasLayer = CanvasLayer.new()
	add_child(canvas)

	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(root)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(margin)
	UIManager.apply_safe_area_margins(margin, 20)

	var vb: VBoxContainer = VBoxContainer.new()
	margin.add_child(vb)

	# --- Top Bar ---
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	vb.add_child(top)

	var coin_panel: PanelContainer = PanelContainer.new()
	coin_panel.add_theme_stylebox_override("panel", UIManager.make_panel_style(UIManager.COL_BG_GLASS, UIManager.COL_GOLD, 12, 1))
	top.add_child(coin_panel)
	_coins_lbl = UIManager.make_label("0 COINS", 20, UIManager.COL_GOLD)
	coin_panel.add_child(_coins_lbl)

	var best_panel: PanelContainer = PanelContainer.new()
	best_panel.add_theme_stylebox_override("panel", UIManager.make_panel_style(UIManager.COL_BG_GLASS, UIManager.COL_TEAL, 12, 1))
	top.add_child(best_panel)
	_best_lbl = UIManager.make_label("BEST: 0", 18, UIManager.COL_TEXT)
	best_panel.add_child(_best_lbl)

	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)

	_remove_ads_btn = Button.new()
	_remove_ads_btn.text = "REMOVE ADS"
	UIManager.style_button(_remove_ads_btn, Color(0.84, 0.36, 0.14), Color.WHITE, 15)
	_remove_ads_btn.pressed.connect(func() -> void: MonetizationManager.buy_sku(MonetizationConfig.SKU_REMOVE_ADS))
	top.add_child(_remove_ads_btn)

	var daily_btn: Button = Button.new()
	daily_btn.text = "REWARDS"
	UIManager.style_button(daily_btn, Color(0.76, 0.56, 0.12), Color(0.06, 0.10, 0.08), 16)
	daily_btn.pressed.connect(func() -> void: _daily_panel.open())
	top.add_child(daily_btn)

	var settings_btn: Button = Button.new()
	settings_btn.text = "SETTINGS"
	UIManager.style_button(settings_btn, Color(0.10, 0.30, 0.32), Color.WHITE, 16)
	settings_btn.pressed.connect(func() -> void: _settings_panel.open())
	top.add_child(settings_btn)

	# --- Title & Play Actions ---
	var mid_sp: Control = Control.new()
	mid_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(mid_sp)

	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 4)
	vb.add_child(title_box)
	title_box.add_child(UIManager.make_label("AMAZON BOAT SURFER", 46, UIManager.COL_GOLD))
	title_box.add_child(UIManager.make_label("Ride the Rapids • Tilt to Steer • Push the Limits", 18, Color(0.88, 0.98, 0.96)))

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 14)
	vb.add_child(btn_row)

	var play_btn: Button = Button.new()
	play_btn.text = "ENDLESS SURF"
	play_btn.custom_minimum_size = Vector2(220, 62)
	UIManager.style_button(play_btn, Color(0.08, 0.64, 0.44), Color.WHITE, 24)
	play_btn.pressed.connect(func() -> void:
		GameState.mode = GameConstants.GameMode.ENDLESS
		GameState.active_stage_id = 1
		get_tree().change_scene_to_file("res://Scenes/Game.tscn")
	)
	btn_row.add_child(play_btn)

	var exp_btn: Button = Button.new()
	exp_btn.text = "EXPEDITION"
	exp_btn.custom_minimum_size = Vector2(180, 62)
	UIManager.style_button(exp_btn, Color(0.12, 0.48, 0.72), Color.WHITE, 22)
	exp_btn.pressed.connect(func() -> void: _open_expedition_panel())
	btn_row.add_child(exp_btn)

	var garage_btn: Button = Button.new()
	garage_btn.text = "GARAGE & SHOP"
	garage_btn.custom_minimum_size = Vector2(200, 62)
	UIManager.style_button(garage_btn, Color(0.86, 0.52, 0.14), Color.WHITE, 21)
	garage_btn.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://Scenes/Garage.tscn"))
	btn_row.add_child(garage_btn)

	var lb_btn: Button = Button.new()
	lb_btn.text = "RANKS"
	lb_btn.custom_minimum_size = Vector2(110, 62)
	UIManager.style_button(lb_btn, Color(0.14, 0.28, 0.30), Color.WHITE, 18)
	lb_btn.pressed.connect(func() -> void:
		PlayGamesManager.sign_in()
		PlayGamesManager.show_leaderboards()
	)
	btn_row.add_child(lb_btn)

	# --- Modal overlays ---
	var center: CenterContainer = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	_settings_panel = SettingsController.new()
	center.add_child(_settings_panel)

	_daily_panel = DailyRewardsUI.new()
	center.add_child(_daily_panel)

	_build_expedition_panel(center)

func _build_expedition_panel(parent: Node) -> void:
	_expedition_panel = PanelContainer.new()
	_expedition_panel.add_theme_stylebox_override("panel", UIManager.make_panel_style(UIManager.COL_BG_CARD, UIManager.COL_TEAL, 18, 2))
	_expedition_panel.custom_minimum_size = Vector2(680, 400)
	_expedition_panel.visible = false
	parent.add_child(_expedition_panel)

func _open_expedition_panel() -> void:
	for c: Node in _expedition_panel.get_children():
		c.queue_free()
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_expedition_panel.add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	vb.add_child(hdr)
	hdr.add_child(UIManager.make_label("EXPEDITION STAGES", 26, UIManager.COL_GOLD))
	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(sp)
	var close_b: Button = Button.new()
	close_b.text = "CLOSE"
	UIManager.style_button(close_b, UIManager.COL_CORAL, Color.WHITE, 15)
	close_b.pressed.connect(func() -> void: _expedition_panel.visible = false)
	hdr.add_child(close_b)

	var unlocked_max: int = int(SaveManager.data.get("expedition_stage_unlocked", 1))
	var stars_map: Dictionary = SaveManager.data.get("expedition_stars", {})

	for st: Dictionary in GameConstants.EXPEDITION_STAGES:
		var sid: int = int(st["id"])
		var row: HBoxContainer = HBoxContainer.new()
		vb.add_child(row)
		var star_cnt: int = int(stars_map.get(str(sid), 0))
		var lbl: Label = UIManager.make_label(
			"Stage %d: %s  (%dm, %d Relics)  [%d/3 ★]" % [sid, str(st["name"]), int(st["distance"]), int(st["relics"]), star_cnt],
			17,
			UIManager.COL_TEXT if sid <= unlocked_max else UIManager.COL_MUTED
		)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var go_btn: Button = Button.new()
		go_btn.text = "PLAY" if sid <= unlocked_max else "LOCKED"
		go_btn.disabled = (sid > unlocked_max)
		UIManager.style_button(go_btn, Color(0.10, 0.56, 0.44), Color.WHITE, 16)
		go_btn.pressed.connect(func() -> void:
			GameState.mode = GameConstants.GameMode.EXPEDITION
			GameState.active_stage_id = sid
			get_tree().change_scene_to_file("res://Scenes/Game.tscn")
		)
		row.add_child(go_btn)

	_expedition_panel.visible = true

func _refresh_top_bar() -> void:
	_coins_lbl.text = "%d COINS" % SaveManager.get_coins()
	_best_lbl.text = "BEST: %d" % int(SaveManager.data.get("high_score", 0))
	_remove_ads_btn.visible = not SaveManager.are_ads_removed()

func _process(delta: float) -> void:
	var dt: float = minf(delta, GameConstants.MAX_DELTA_TIME)
	_wave_field.advance(dt)
	_streamer.update_world(dt, _boat.global_position, _env_ctrl)
	_env_ctrl.follow_target(_boat.global_position, dt)
	_camera.update_camera(dt, 0.45, _boat.current_steer, false)
