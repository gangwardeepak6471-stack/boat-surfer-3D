extends Node
## Autoload singleton: GraphicsManager
## Hardware auto-detection, 4 Graphics Tiers (Ultra 120FPS / High 60-90 / Medium 60 / Low 30-60),
## dynamic resolution scaling (DRS) & 3-second rolling FPS thermal watchdog.

signal tier_changed(new_tier: int)
signal resolution_scale_changed(scale: float)

var current_tier: int = GameConstants.GraphicsTier.HIGH
var drs_scale: float = 1.0
var fps_display: float = 60.0
var renderer_name: String = "Unknown"
var detected_ram_mb: int = 4096
var detected_refresh_hz: float = 60.0
var is_gles3_fallback: bool = false

# Rolling 3-second frame-time buffer (pre-allocated, zero GC!)
const SAMPLE_CAPACITY: int = 180
var _frame_times: PackedFloat32Array = PackedFloat32Array()
var _sample_idx: int = 0
var _sample_count: int = 0
var _time_since_check: float = 0.0
var _low_fps_streak: int = 0
var _high_fps_streak: int = 0
var _fps_accum: float = 0.0
var _fps_frames: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_frame_times.resize(SAMPLE_CAPACITY)
	_detect_hardware()
	var saved_tier: int = int(SaveManager.get_setting("graphics_tier", -1))
	if saved_tier >= GameConstants.GraphicsTier.LOW and saved_tier <= GameConstants.GraphicsTier.ULTRA:
		apply_tier(saved_tier, false)
	else:
		apply_tier(auto_select_tier(), false)

func _detect_hardware() -> void:
	renderer_name = RenderingServer.get_video_adapter_name()
	if renderer_name == "":
		renderer_name = "Software/Headless"
	var method: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "mobile"))
	is_gles3_fallback = (method == "gl_compatibility")
	detected_refresh_hz = maxf(60.0, DisplayServer.screen_get_refresh_rate())
	var mem: Dictionary = OS.get_memory_info()
	if mem.has("physical"):
		var phys_bytes: int = int(mem["physical"])
		if phys_bytes > 0:
			detected_ram_mb = phys_bytes / (1024 * 1024)

func auto_select_tier() -> int:
	if is_gles3_fallback or detected_ram_mb <= 3200:
		return GameConstants.GraphicsTier.LOW
	if detected_ram_mb <= 4800:
		return GameConstants.GraphicsTier.MEDIUM
	if detected_refresh_hz >= 100.0 and detected_ram_mb >= 7000:
		return GameConstants.GraphicsTier.ULTRA
	return GameConstants.GraphicsTier.HIGH

static func get_tier_name(tier: int) -> String:
	match tier:
		GameConstants.GraphicsTier.ULTRA: return "Ultra (120 FPS)"
		GameConstants.GraphicsTier.HIGH: return "High (60-90 FPS)"
		GameConstants.GraphicsTier.MEDIUM: return "Medium (60 FPS)"
		_: return "Low / Battery Saver"

static func get_tier_budget(tier: int) -> Dictionary:
	match tier:
		GameConstants.GraphicsTier.ULTRA:
			return {
				"target_fps": 120,
				"shadow_size": 2048,
				"shadows_enabled": true,
				"foliage_density": 1.0,
				"god_rays": true,
				"ssao": true,
				"glow": true,
				"volumetric_mist": true,
				"particle_cap": 180,
				"draw_distance": 340.0,
				"use_low_water": false,
				"base_scale": 1.0,
			}
		GameConstants.GraphicsTier.HIGH:
			return {
				"target_fps": 90,
				"shadow_size": 1024,
				"shadows_enabled": true,
				"foliage_density": 0.78,
				"god_rays": true,
				"ssao": false,
				"glow": true,
				"volumetric_mist": true,
				"particle_cap": 110,
				"draw_distance": 265.0,
				"use_low_water": false,
				"base_scale": 0.95,
			}
		GameConstants.GraphicsTier.MEDIUM:
			return {
				"target_fps": 60,
				"shadow_size": 512,
				"shadows_enabled": true,
				"foliage_density": 0.55,
				"god_rays": false,
				"ssao": false,
				"glow": false,
				"volumetric_mist": false,
				"particle_cap": 64,
				"draw_distance": 210.0,
				"use_low_water": false,
				"base_scale": 0.85,
			}
		_:
			return {
				"target_fps": 60,
				"shadow_size": 0,
				"shadows_enabled": false,
				"foliage_density": 0.35,
				"god_rays": false,
				"ssao": false,
				"glow": false,
				"volumetric_mist": false,
				"particle_cap": 30,
				"draw_distance": 165.0,
				"use_low_water": true,
				"base_scale": 0.75,
			}

func get_active_budget() -> Dictionary:
	return get_tier_budget(current_tier)

func apply_tier(tier: int, persist: bool = true) -> void:
	current_tier = clampi(tier, GameConstants.GraphicsTier.LOW, GameConstants.GraphicsTier.ULTRA)
	var b: Dictionary = get_tier_budget(current_tier)
	Engine.max_fps = int(b["target_fps"])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	drs_scale = float(b["base_scale"])
	_apply_viewport_scale(drs_scale)
	if persist:
		SaveManager.set_setting("graphics_tier", current_tier)
	tier_changed.emit(current_tier)

func _apply_viewport_scale(scale_val: float) -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.scaling_3d_scale = clampf(scale_val, 0.70, 1.0)
	resolution_scale_changed.emit(clampf(scale_val, 0.70, 1.0))

func evaluate_watchdog_sample(avg_frame_time_s: float, target_fps: int) -> float:
	# Pure helper tested in headless CI: returns recommended delta scale adjustment.
	if avg_frame_time_s <= 0.0:
		return 0.0
	var avg_fps: float = 1.0 / avg_frame_time_s
	var low_threshold: float = float(target_fps) * 0.72
	var high_threshold: float = float(target_fps) * 0.94
	if avg_fps < low_threshold:
		return -0.06
	elif avg_fps > high_threshold:
		return 0.03
	return 0.0

func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	_frame_times[_sample_idx] = delta
	_sample_idx = (_sample_idx + 1) % SAMPLE_CAPACITY
	_sample_count = mini(_sample_count + 1, SAMPLE_CAPACITY)

	_fps_accum += delta
	_fps_frames += 1
	if _fps_accum >= 0.4:
		fps_display = float(_fps_frames) / maxf(_fps_accum, 0.001)
		_fps_accum = 0.0
		_fps_frames = 0

	if not bool(SaveManager.get_setting("dynamic_resolution", true)):
		return
	if GameState.phase != GameConstants.RunPhase.PLAYING:
		return

	_time_since_check += delta
	if _time_since_check < 3.0 or _sample_count < 30:
		return
	_time_since_check = 0.0

	var sum_t: float = 0.0
	for i: int in range(_sample_count):
		sum_t += _frame_times[i]
	var avg_t: float = sum_t / float(_sample_count)
	var target_fps: int = int(get_tier_budget(current_tier)["target_fps"])
	var adjust: float = evaluate_watchdog_sample(avg_t, target_fps)

	if adjust < 0.0:
		_low_fps_streak += 1
		_high_fps_streak = 0
		var next_scale: float = clampf(drs_scale + adjust, 0.70, 1.0)
		if absf(next_scale - drs_scale) > 0.005:
			drs_scale = next_scale
			_apply_viewport_scale(drs_scale)
		elif _low_fps_streak >= 3 and current_tier > GameConstants.GraphicsTier.LOW:
			# Thermal throttle protection: seamlessly step down tier without pausing gameplay
			_low_fps_streak = 0
			apply_tier(current_tier - 1, false)
	elif adjust > 0.0:
		_high_fps_streak += 1
		_low_fps_streak = 0
		var base_s: float = float(get_tier_budget(current_tier)["base_scale"])
		if _high_fps_streak >= 2 and drs_scale < base_s:
			drs_scale = minf(base_s, drs_scale + adjust)
			_apply_viewport_scale(drs_scale)
