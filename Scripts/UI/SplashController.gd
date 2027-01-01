extends Control
## Splash Screen: initializes hardware detection, shader pre-warming, and audio synthesis,
## then transitions seamlessly to MainMenu.tscn.

var _progress_bar: ProgressBar
var _status_lbl: Label
var _stage: int = 0
var _timer: float = 0.0
var _prewarmer: ShaderPrewarmer

func _ready() -> void:
	GameState.set_phase(GameConstants.RunPhase.BOOT)
	_build_ui()
	_prewarmer = ShaderPrewarmer.new()
	add_child(_prewarmer)

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.03, 0.14, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 18)
	center.add_child(vb)

	var title: Label = UIManager.make_label("AMAZON BOAT SURFER", 48, UIManager.COL_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	var sub: Label = UIManager.make_label("High-Speed Rainforest Water Physics", 20, UIManager.COL_TEAL)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	_progress_bar = ProgressBar.new()
	_progress_bar.custom_minimum_size = Vector2(460, 22)
	_progress_bar.max_value = 100.0
	_progress_bar.value = 10.0
	_progress_bar.show_percentage = false
	vb.add_child(_progress_bar)

	_status_lbl = UIManager.make_label("Detecting Android hardware & refresh rate...", 16, UIManager.COL_MUTED)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_status_lbl)

func _process(delta: float) -> void:
	_timer += delta
	match _stage:
		0:
			if _timer >= 0.18:
				_progress_bar.value = 42.0
				var tname: String = GraphicsManager.get_tier_name(GraphicsManager.current_tier)
				_status_lbl.text = "Graphics Preset: %s | Pre-warming shaders..." % tname
				_stage = 1
		1:
			if _timer >= 0.42:
				var warmed: int = _prewarmer.prewarm_all(self)
				_progress_bar.value = 78.0
				_status_lbl.text = "Compiled %d PBR & water shader variants | Initializing store..." % warmed
				_stage = 2
		2:
			if _timer >= 0.72:
				_progress_bar.value = 100.0
				_status_lbl.text = "Ready to surf!"
				_stage = 3
		3:
			if _timer >= 0.92:
				_stage = 4
				get_tree().change_scene_to_file("res://Scenes/MainMenu.tscn")
