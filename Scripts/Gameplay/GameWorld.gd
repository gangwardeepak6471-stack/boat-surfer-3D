class_name GameWorld
extends Node3D
## Main playable scene orchestrator linking WaveField, BoatController, WorldStreamer,
## EnvironmentController, VFXManager, FollowCamera, HUD, Pause, Settings, and EndRun flows.

var wave_field: WaveField
var env_ctrl: EnvironmentController
var boat: BoatController
var streamer: WorldStreamer
var vfx: VFXManager
var camera: FollowCamera
var hud: HUDController
var end_run: EndRunController
var settings_panel: SettingsController
var pause_panel: PanelContainer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 3
	_build_world()
	_build_ui()
	_start_new_run()

func _build_world() -> void:
	wave_field = WaveField.new()

	env_ctrl = EnvironmentController.new()
	add_child(env_ctrl)

	vfx = VFXManager.new()
	add_child(vfx)

	boat = BoatController.new()
	boat.name = "PlayerBoat"
	boat.wave_field = wave_field
	boat.splashed.connect(func(pos: Vector3, intensity: float) -> void: vfx.spawn_splash(pos, intensity))
	boat.damaged.connect(_on_boat_damaged)
	boat.nitro_activated.connect(func() -> void: camera.add_shake(0.28))
	add_child(boat)
	vfx.attach_boat_trails(boat)

	streamer = WorldStreamer.new()
	streamer.name = "WorldStreamer"
	add_child(streamer)
	streamer.setup(wave_field, boat)

	camera = FollowCamera.new()
	camera.name = "ChaseCamera"
	camera.target = boat
	camera.current = true
	add_child(camera)

	GameState.revive_requested.connect(func() -> void:
		boat.invuln_timer = GameConstants.REVIVE_INVULN_TIME
		boat.linear_velocity = Vector3(0.0, 0.0, -14.0)
	)
	GameState.stage_completed.connect(func(_sid: int) -> void:
		end_run.show_game_over()
	)

func _build_ui() -> void:
	var canvas: CanvasLayer = CanvasLayer.new()
	canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(canvas)

	var root: Control = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0)

	hud = HUDController.new()
	hud.pause_pressed.connect(_toggle_pause)
	root.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0)

	var center: CenterContainer = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0)

	# Pause modal
	pause_panel = PanelContainer.new()
	pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_panel.add_theme_stylebox_override("panel", UIManager.make_panel_style(UIManager.COL_BG_CARD, UIManager.COL_TEAL, 18, 2))
	pause_panel.custom_minimum_size = Vector2(400, 260)
	pause_panel.visible = false
	center.add_child(pause_panel)

	var pvb: VBoxContainer = VBoxContainer.new()
	pvb.alignment = BoxContainer.ALIGNMENT_CENTER
	pvb.add_theme_constant_override("separation", 12)
	pause_panel.add_child(pvb)
	var p_lbl: Label = UIManager.make_label("PAUSED", 32, UIManager.COL_GOLD)
	p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pvb.add_child(p_lbl)

	var resume_b: Button = Button.new()
	resume_b.text = "RESUME"
	UIManager.style_button(resume_b, Color(0.08, 0.62, 0.42), Color.WHITE, 20)
	resume_b.pressed.connect(_toggle_pause)
	pvb.add_child(resume_b)

	var set_b: Button = Button.new()
	set_b.text = "SETTINGS"
	UIManager.style_button(set_b, Color(0.12, 0.40, 0.52), Color.WHITE, 18)
	set_b.pressed.connect(func() -> void: settings_panel.open())
	pvb.add_child(set_b)

	var restart_b: Button = Button.new()
	restart_b.text = "RESTART"
	UIManager.style_button(restart_b, Color(0.84, 0.52, 0.14), Color.WHITE, 18)
	restart_b.pressed.connect(func() -> void:
		pause_panel.visible = false
		_start_new_run()
	)
	pvb.add_child(restart_b)

	var menu_b: Button = Button.new()
	menu_b.text = "MAIN MENU"
	UIManager.style_button(menu_b, Color(0.28, 0.24, 0.24), Color.WHITE, 18)
	menu_b.pressed.connect(func() -> void:
		get_tree().paused = false
		get_tree().change_scene_to_file("res://Scenes/MainMenu.tscn")
	)
	pvb.add_child(menu_b)

	settings_panel = SettingsController.new()
	settings_panel.closed.connect(func() -> void: hud.refresh_control_visibility())
	center.add_child(settings_panel)

	end_run = EndRunController.new()
	end_run.retry_requested.connect(_start_new_run)
	end_run.menu_requested.connect(func() -> void:
		get_tree().paused = false
		get_tree().change_scene_to_file("res://Scenes/MainMenu.tscn")
	)
	end_run.garage_requested.connect(func() -> void:
		get_tree().paused = false
		get_tree().change_scene_to_file("res://Scenes/Garage.tscn")
	)
	center.add_child(end_run)

func _start_new_run() -> void:
	get_tree().paused = false
	pause_panel.visible = false
	end_run.visible = false
	InputManager.reset_touch_state()
	InputManager.request_calibration()
	boat.apply_selected_boat()
	GameState.start_run(GameState.mode, GameState.active_stage_id)
	streamer.reset_world(GameState.current_biome, GameState.current_weather)
	env_ctrl.apply_weather(GameState.current_weather, true)
	boat.reset_for_run(Vector3(0.0, 0.9, 0.0))
	hud.refresh_control_visibility()

func _toggle_pause() -> void:
	if GameState.phase == GameConstants.RunPhase.PLAYING:
		GameState.set_phase(GameConstants.RunPhase.PAUSED)
		pause_panel.visible = true
	elif GameState.phase == GameConstants.RunPhase.PAUSED:
		settings_panel.visible = false
		pause_panel.visible = false
		GameState.set_phase(GameConstants.RunPhase.PLAYING)

func _on_boat_damaged(_pos: Vector3, _hull_left: int, lethal: bool) -> void:
	camera.add_shake(0.9 if lethal else 0.55)
	if lethal:
		if not GameState.revive_used:
			end_run.show_revive_prompt()
		else:
			end_run.show_game_over()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_toggle_pause()

func _process(delta: float) -> void:
	var dt: float = minf(delta, GameConstants.MAX_DELTA_TIME)
	wave_field.advance(dt)
	streamer.update_world(dt, boat.global_position, env_ctrl)
	env_ctrl.follow_target(boat.global_position, dt)
	vfx.update_vfx(dt, boat.nitro_active, env_ctrl.current_rain_intensity, boat.get_hull_speed_ratio(), boat.is_grounded_water)
	camera.update_camera(dt, boat.get_hull_speed_ratio(), boat.current_steer, boat.nitro_active)
	hud.update_hud(dt, vfx.droplet_amount)
