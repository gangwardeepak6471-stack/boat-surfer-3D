class_name DailyRewardsUI
extends PanelContainer
## Daily Login Rewards streak panel + Mission Checklist with Claim buttons.

signal closed

var _list_box: VBoxContainer
var _daily_btn: Button
var _status_lbl: Label

func _ready() -> void:
	add_theme_stylebox_override("panel", UIManager.make_panel_style(UIManager.COL_BG_CARD, UIManager.COL_GOLD, 18, 2))
	custom_minimum_size = Vector2(620, 420)
	_build_ui()
	visible = false

func _build_ui() -> void:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	add_child(vb)

	var header: HBoxContainer = HBoxContainer.new()
	vb.add_child(header)
	header.add_child(UIManager.make_label("DAILY REWARDS & MISSIONS", 26, UIManager.COL_GOLD))
	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp)
	var x_btn: Button = Button.new()
	x_btn.text = "CLOSE"
	UIManager.style_button(x_btn, UIManager.COL_CORAL, Color.WHITE, 15)
	x_btn.pressed.connect(func() -> void:
		visible = false
		closed.emit()
	)
	header.add_child(x_btn)

	_daily_btn = Button.new()
	UIManager.style_button(_daily_btn, Color(0.88, 0.64, 0.12), Color(0.08, 0.12, 0.10), 18)
	_daily_btn.pressed.connect(func() -> void:
		var got: int = MissionManager.claim_daily_reward()
		_status_lbl.text = "Claimed +%d Coins!" % got if got > 0 else "Already claimed today."
		refresh()
	)
	vb.add_child(_daily_btn)

	vb.add_child(UIManager.make_label("ACTIVE MISSIONS", 18, UIManager.COL_TEAL))
	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 8)
	vb.add_child(_list_box)

	_status_lbl = UIManager.make_label("", 15, UIManager.COL_GOLD)
	vb.add_child(_status_lbl)

func refresh() -> void:
	if MissionManager.can_claim_daily_reward():
		_daily_btn.disabled = false
		_daily_btn.text = "CLAIM DAY %d LOGIN REWARD (+%d COINS)" % [
			MissionManager.get_daily_streak() + 1,
			MissionManager.get_next_daily_reward_amount()
		]
	else:
		_daily_btn.disabled = true
		_daily_btn.text = "DAILY REWARD CLAIMED TODAY"

	for c: Node in _list_box.get_children():
		c.queue_free()

	for m: Dictionary in MissionManager.get_active_missions():
		var row: HBoxContainer = HBoxContainer.new()
		_list_box.add_child(row)
		var txt: String = "%s   (%d / %d)   +%d" % [
			str(m["title"]),
			mini(int(m["current"]), int(m["target"])),
			int(m["target"]),
			int(m["reward"])
		]
		var lbl: Label = UIManager.make_label(txt, 17, UIManager.COL_TEXT)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var claim: Button = Button.new()
		claim.text = "CLAIM" if bool(m["completed"]) else "ACTIVE"
		claim.disabled = not bool(m["completed"])
		UIManager.style_button(claim, Color(0.10, 0.62, 0.36), Color.WHITE, 14)
		var mid: String = str(m["id"])
		claim.pressed.connect(func() -> void:
			var r: int = MissionManager.claim_mission(mid)
			_status_lbl.text = "Mission complete! +%d Coins" % r
			refresh()
		)
		row.add_child(claim)

func open() -> void:
	_status_lbl.text = ""
	refresh()
	visible = true
