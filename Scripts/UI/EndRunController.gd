class_name EndRunController
extends PanelContainer
## Handles Crash/Revive Prompt (Rewarded Video Ad hook) and Game Over Summary
## (2x Run Coins Rewarded Ad hook, score breakdown, retry, garage, menu, capped interstitial).

signal retry_requested
signal menu_requested
signal garage_requested

var _title_lbl: Label
var _summary_lbl: Label
var _revive_box: HBoxContainer
var _gameover_box: VBoxContainer
var _double_btn: Button
var _revive_btn: Button
var _last_summary_text: String = ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_stylebox_override("panel", UIManager.make_panel_style(UIManager.COL_BG_CARD, UIManager.COL_GOLD, 20, 2))
	custom_minimum_size = Vector2(540, 340)
	_build_ui()
	MonetizationManager.reward_granted.connect(_on_reward_granted)
	visible = false

func _build_ui() -> void:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(vb)

	_title_lbl = UIManager.make_label("HULL BREACHED!", 34, UIManager.COL_CORAL)
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_title_lbl)

	_summary_lbl = UIManager.make_label("", 20, UIManager.COL_TEXT)
	_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_summary_lbl)

	_revive_box = HBoxContainer.new()
	_revive_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_revive_box.add_theme_constant_override("separation", 16)
	vb.add_child(_revive_box)

	_revive_btn = Button.new()
	_revive_btn.text = "WATCH AD TO REVIVE"
	UIManager.style_button(_revive_btn, Color(0.10, 0.64, 0.36), Color.WHITE, 19)
	_revive_btn.pressed.connect(func() -> void: MonetizationManager.watch_rewarded_revive())
	_revive_box.add_child(_revive_btn)

	var skip_btn: Button = Button.new()
	skip_btn.text = "END RUN"
	UIManager.style_button(skip_btn, Color(0.32, 0.24, 0.24), Color.WHITE, 18)
	skip_btn.pressed.connect(show_game_over)
	_revive_box.add_child(skip_btn)

	_gameover_box = VBoxContainer.new()
	_gameover_box.add_theme_constant_override("separation", 10)
	vb.add_child(_gameover_box)

	_double_btn = Button.new()
	_double_btn.text = "2x RUN COINS (WATCH AD)"
	UIManager.style_button(_double_btn, Color(0.86, 0.62, 0.10), Color(0.08, 0.12, 0.10), 19)
	_double_btn.pressed.connect(func() -> void: MonetizationManager.watch_rewarded_double_coins())
	_gameover_box.add_child(_double_btn)

	var actions: HBoxContainer = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 12)
	_gameover_box.add_child(actions)

	var retry_btn: Button = Button.new()
	retry_btn.text = "PLAY AGAIN"
	UIManager.style_button(retry_btn, Color(0.08, 0.56, 0.48), Color.WHITE, 19)
	retry_btn.pressed.connect(func() -> void:
		visible = false
		retry_requested.emit()
	)
	actions.add_child(retry_btn)

	var garage_btn: Button = Button.new()
	garage_btn.text = "GARAGE"
	UIManager.style_button(garage_btn, Color(0.14, 0.36, 0.52), Color.WHITE, 18)
	garage_btn.pressed.connect(func() -> void:
		visible = false
		garage_requested.emit()
	)
	actions.add_child(garage_btn)

	var menu_btn: Button = Button.new()
	menu_btn.text = "MENU"
	UIManager.style_button(menu_btn, Color(0.18, 0.28, 0.28), Color.WHITE, 18)
	menu_btn.pressed.connect(func() -> void:
		visible = false
		menu_requested.emit()
	)
	actions.add_child(menu_btn)

func show_revive_prompt() -> void:
	GameState.set_phase(GameConstants.RunPhase.REVIVE_PROMPT)
	_title_lbl.text = "WIPEOUT!"
	_title_lbl.add_theme_color_override("font_color", UIManager.COL_CORAL)
	_summary_lbl.text = "Distance: %d m   |   Coins: %d\nRevive with temporary Shield?" % [int(GameState.run_distance), GameState.run_coins]
	_revive_box.visible = true
	_gameover_box.visible = false
	visible = true

func show_game_over() -> void:
	var res: Dictionary = GameState.finalize_run()
	var is_new_best: bool = bool(res.get("is_new_best", false))
	var stage_reward: int = int(res.get("stage_reward", 0))
	if GameState.run_stage_won:
		_title_lbl.text = "EXPEDITION COMPLETE!"
		_title_lbl.add_theme_color_override("font_color", UIManager.COL_GOLD)
	else:
		_title_lbl.text = "RUN SUMMARY"
		_title_lbl.add_theme_color_override("font_color", UIManager.COL_TEAL)

	var best_tag: String = "  (NEW BEST!)" if is_new_best else ""
	var stage_line: String = ("\nStage Bonus: +%d Coins" % stage_reward) if stage_reward > 0 else ""
	_last_summary_text = "Score: %d%s\nDistance: %d m   |   Coins: %d\nNear-Misses: %d   |   Jumps: %d%s" % [
		int(GameState.run_score),
		best_tag,
		int(GameState.run_distance),
		GameState.run_coins,
		GameState.run_near_misses,
		GameState.run_jumps,
		stage_line
	]
	_summary_lbl.text = _last_summary_text
	_double_btn.disabled = (GameState.run_coins <= 0 or GameState.doubled_coins_claimed)
	_double_btn.text = "2x RUN COINS (WATCH AD)" if not _double_btn.disabled else "2x COINS CLAIMED"
	_revive_box.visible = false
	_gameover_box.visible = true
	visible = true
	MonetizationManager.try_show_post_run_interstitial()

func _on_reward_granted(reward_type: String) -> void:
	if reward_type == "revive":
		visible = false
	elif reward_type == "double_coins":
		_double_btn.disabled = true
		_double_btn.text = "2x COINS CLAIMED (+%d)" % GameState.run_coins
		_summary_lbl.text = _last_summary_text + "\nBonus Coins Credited!"
