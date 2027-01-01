extends Node3D
## 3D Garage & Shop turntable: browse all 5 boats, inspect stat bars, buy/upgrade using coins,
## claim Free Daily Ad Coins, or purchase IAP packs (Remove Ads, Coin Packs, Pro Boat Bundle).

var _env_ctrl: EnvironmentController
var _turntable: Node3D
var _camera: Camera3D
var _current_idx: int = 0
var _coins_lbl: Label
var _name_lbl: Label
var _desc_lbl: Label
var _stats_box: VBoxContainer
var _action_btn: Button
var _upgrades_box: VBoxContainer
var _toast_lbl: Label

func _ready() -> void:
	GameState.set_phase(GameConstants.RunPhase.GARAGE)
	_current_idx = BoatCatalog.get_boat_index(SaveManager.get_selected_boat())
	_setup_stage()
	_build_ui()
	SaveManager.save_changed.connect(_refresh_ui)
	MonetizationManager.store_purchase_result.connect(func(_sku: String, ok: bool, msg: String) -> void:
		_toast_lbl.text = msg if ok else "Purchase failed: " + msg
		_refresh_ui()
	)
	_refresh_ui()

func _setup_stage() -> void:
	_env_ctrl = EnvironmentController.new()
	add_child(_env_ctrl)
	_env_ctrl.apply_weather(GameConstants.TimeOfDay.AMBER_SUNSET, true)

	# Water pedestal
	var water_mi: MeshInstance3D = MeshInstance3D.new()
	water_mi.mesh = ProceduralMeshFactory.build_water_plane_mesh(60.0, 60.0, 14, 14)
	water_mi.material_override = TextureFactory.get_water_material(GraphicsManager.current_tier == GameConstants.GraphicsTier.LOW)
	water_mi.position.y = -0.3
	add_child(water_mi)

	_turntable = Node3D.new()
	_turntable.name = "Turntable"
	_turntable.position = Vector3(-1.4, 0.25, 0.0)
	add_child(_turntable)

	_camera = Camera3D.new()
	_camera.current = true
	add_child(_camera)
	_camera.look_at_from_position(Vector3(1.4, 3.2, 7.6), Vector3(-0.3, 0.9, 0.0), Vector3.UP)

func _rebuild_turntable_model() -> void:
	for c: Node in _turntable.get_children():
		c.queue_free()
	var boat_def: Dictionary = BoatCatalog.BOATS[_current_idx]
	var model: Node3D = ProceduralMeshFactory.build_boat_model(boat_def)
	_turntable.add_child(model)

func _build_ui() -> void:
	var canvas: CanvasLayer = CanvasLayer.new()
	add_child(canvas)

	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(root)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(margin)
	UIManager.apply_safe_area_margins(margin, 18)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	margin.add_child(vb)

	# Top bar
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	vb.add_child(top)
	var back_btn: Button = Button.new()
	back_btn.text = "< MENU"
	UIManager.style_button(back_btn, Color(0.12, 0.30, 0.32), Color.WHITE, 18)
	back_btn.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://Scenes/MainMenu.tscn"))
	top.add_child(back_btn)
	top.add_child(UIManager.make_label("GARAGE & SHOP", 28, UIManager.COL_GOLD))
	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	_coins_lbl = UIManager.make_label("0 COINS", 22, UIManager.COL_GOLD)
	top.add_child(_coins_lbl)

	# Body split: left preview arrows, right info/upgrades/store card
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	vb.add_child(body)

	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(left_col)
	var l_sp: Control = Control.new()
	l_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(l_sp)
	var nav_hb: HBoxContainer = HBoxContainer.new()
	nav_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	nav_hb.add_theme_constant_override("separation", 24)
	left_col.add_child(nav_hb)

	var prev_btn: Button = Button.new()
	prev_btn.text = "< PREV"
	UIManager.style_button(prev_btn, Color(0.10, 0.38, 0.42), Color.WHITE, 18)
	prev_btn.pressed.connect(func() -> void:
		_current_idx = (_current_idx - 1 + BoatCatalog.BOATS.size()) % BoatCatalog.BOATS.size()
		_refresh_ui()
	)
	nav_hb.add_child(prev_btn)

	var next_btn: Button = Button.new()
	next_btn.text = "NEXT >"
	UIManager.style_button(next_btn, Color(0.10, 0.38, 0.42), Color.WHITE, 18)
	next_btn.pressed.connect(func() -> void:
		_current_idx = (_current_idx + 1) % BoatCatalog.BOATS.size()
		_refresh_ui()
	)
	nav_hb.add_child(next_btn)

	# Right panel
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIManager.make_panel_style(UIManager.COL_BG_CARD, UIManager.COL_TEAL, 16, 2))
	card.custom_minimum_size = Vector2(460, 0)
	body.add_child(card)

	var scroll: ScrollContainer = ScrollContainer.new()
	card.add_child(scroll)
	var cv: VBoxContainer = VBoxContainer.new()
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_theme_constant_override("separation", 8)
	scroll.add_child(cv)

	_name_lbl = UIManager.make_label("", 26, UIManager.COL_GOLD)
	cv.add_child(_name_lbl)
	_desc_lbl = UIManager.make_label("", 15, UIManager.COL_MUTED)
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(_desc_lbl)

	_stats_box = VBoxContainer.new()
	_stats_box.add_theme_constant_override("separation", 4)
	cv.add_child(_stats_box)

	_action_btn = Button.new()
	UIManager.style_button(_action_btn, Color(0.08, 0.62, 0.42), Color.WHITE, 19)
	_action_btn.pressed.connect(_on_boat_action)
	cv.add_child(_action_btn)

	cv.add_child(UIManager.make_label("UPGRADES", 16, UIManager.COL_TEAL))
	_upgrades_box = VBoxContainer.new()
	_upgrades_box.add_theme_constant_override("separation", 6)
	cv.add_child(_upgrades_box)

	# Store section (Coin Packs, Pro Bundle, Free Ad Coins, Remove Ads)
	cv.add_child(UIManager.make_label("STORE", 16, UIManager.COL_GOLD))

	var free_btn: Button = Button.new()
	free_btn.text = "FREE DAILY +250 COINS (WATCH AD)"
	UIManager.style_button(free_btn, Color(0.84, 0.60, 0.12), Color(0.08, 0.12, 0.10), 15)
	free_btn.pressed.connect(func() -> void: MonetizationManager.watch_rewarded_daily_coins())
	cv.add_child(free_btn)

	_add_iap_btn(cv, "1,000 Coins", MonetizationConfig.SKU_COINS_SMALL, Color(0.14, 0.42, 0.56))
	_add_iap_btn(cv, "3,500 Coins", MonetizationConfig.SKU_COINS_MEDIUM, Color(0.14, 0.46, 0.58))
	_add_iap_btn(cv, "12,000 Mega Coins", MonetizationConfig.SKU_COINS_MEGA, Color(0.16, 0.50, 0.62))
	_add_iap_btn(cv, "Remove Ads", MonetizationConfig.SKU_REMOVE_ADS, Color(0.84, 0.36, 0.14))
	_add_iap_btn(cv, "Pro Boat Bundle (Hyper-Catamaran + 5,000)", MonetizationConfig.SKU_PRO_BOAT_BUNDLE, Color(0.76, 0.22, 0.38))

	_toast_lbl = UIManager.make_label("", 14, UIManager.COL_TEAL)
	cv.add_child(_toast_lbl)

func _add_iap_btn(parent: Node, label: String, sku: String, col: Color) -> void:
	var btn: Button = Button.new()
	btn.text = "%s — %s" % [label, MonetizationManager.billing.get_price_label(sku)]
	UIManager.style_button(btn, col, Color.WHITE, 14)
	btn.pressed.connect(func() -> void: MonetizationManager.buy_sku(sku))
	parent.add_child(btn)

func _on_boat_action() -> void:
	var boat: Dictionary = BoatCatalog.BOATS[_current_idx]
	var bid: String = str(boat["id"])
	if SaveManager.is_boat_unlocked(bid):
		SaveManager.set_selected_boat(bid)
		_toast_lbl.text = "%s selected!" % str(boat["name"])
	else:
		if SaveManager.buy_boat(bid):
			_toast_lbl.text = "Unlocked %s!" % str(boat["name"])
		else:
			_toast_lbl.text = "Not enough coins!"
	_refresh_ui()

func _refresh_ui() -> void:
	_rebuild_turntable_model()
	_coins_lbl.text = "%d COINS" % SaveManager.get_coins()
	var boat: Dictionary = BoatCatalog.BOATS[_current_idx]
	var bid: String = str(boat["id"])
	var unlocked: bool = SaveManager.is_boat_unlocked(bid)
	var selected: bool = (SaveManager.get_selected_boat() == bid)
	var upgrades: Dictionary = SaveManager.get_boat_upgrades(bid)
	var eff: Dictionary = BoatCatalog.compute_effective_stats(bid, upgrades)

	_name_lbl.text = str(boat["name"])
	_desc_lbl.text = str(boat["desc"])

	for c: Node in _stats_box.get_children():
		c.queue_free()
	_add_stat_bar("Top Speed", float(eff["top_speed"]), 60.0)
	_add_stat_bar("Acceleration", float(eff["acceleration"]), 42.0)
	_add_stat_bar("Handling", float(eff["handling"]), 1.9)
	_add_stat_bar("Hull Durability", float(eff["hull_durability"]), 6.0)

	if selected:
		_action_btn.text = "SELECTED"
		_action_btn.disabled = true
	elif unlocked:
		_action_btn.text = "EQUIP BOAT"
		_action_btn.disabled = false
	else:
		_action_btn.text = "UNLOCK (%d COINS)" % int(boat["price"])
		_action_btn.disabled = false

	for c: Node in _upgrades_box.get_children():
		c.queue_free()
	for key: String in BoatCatalog.UPGRADE_KEYS:
		var lvl: int = int(upgrades.get(key, 0))
		var cost: int = BoatCatalog.get_upgrade_cost(lvl)
		var row: HBoxContainer = HBoxContainer.new()
		_upgrades_box.add_child(row)
		var lbl: Label = UIManager.make_label("%s  Lv %d/%d" % [key.capitalize(), lvl, BoatCatalog.MAX_UPGRADE_LEVEL], 15, UIManager.COL_TEXT)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var ub: Button = Button.new()
		if lvl >= BoatCatalog.MAX_UPGRADE_LEVEL:
			ub.text = "MAX"
			ub.disabled = true
		else:
			ub.text = "%d" % cost
			ub.disabled = not unlocked
		UIManager.style_button(ub, Color(0.10, 0.50, 0.42), Color.WHITE, 14)
		ub.pressed.connect(func() -> void:
			if SaveManager.buy_upgrade(bid, key):
				_toast_lbl.text = "%s upgraded!" % key.capitalize()
			else:
				_toast_lbl.text = "Need more coins!"
			_refresh_ui()
		)
		row.add_child(ub)

func _add_stat_bar(title: String, val: float, max_val: float) -> void:
	var hb: HBoxContainer = HBoxContainer.new()
	_stats_box.add_child(hb)
	var l: Label = UIManager.make_label(title, 14, UIManager.COL_MUTED)
	l.custom_minimum_size = Vector2(128, 0)
	hb.add_child(l)
	var pb: ProgressBar = ProgressBar.new()
	pb.max_value = max_val
	pb.value = val
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 14)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(pb)

func _process(delta: float) -> void:
	if _turntable != null:
		_turntable.rotation.y += delta * 0.48
		_turntable.position.y = 0.25 + sin(float(Time.get_ticks_msec()) * 0.0022) * 0.08
