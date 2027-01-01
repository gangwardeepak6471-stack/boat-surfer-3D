extends Node
## Autoload singleton: InputManager
## Android Landscape Gravity + Accelerometer tilt steering (zero gyro dependency!),
## auto orientation handling (SCREEN_LANDSCAPE vs SCREEN_REVERSE_LANDSCAPE),
## smooth calibration, Invert Tilt toggle, live steering telemetry for HUD needle,
## and conflict-free multi-touch Split-Screen Throttle (Right / 2x-tap Nitro) & Brake (Left).

signal calibration_completed(neutral_y_norm: float)

const GRAVITY_MPS2: float = 9.81
const FULL_TILT_SIN: float = 0.40 # ~23.6 degrees comfortable wrist tilt -> full +/-1.0 steer
const LOW_PASS_ALPHA: float = 0.25
const DOUBLE_TAP_WINDOW_MS: int = 320
const CALIBRATION_SAMPLE_TARGET: int = 8

var steer_value: float = 0.0
var raw_tilt_steer: float = 0.0 # Exposed for live HUD steering needle
var throttle_value: float = 0.0
var brake_value: float = 0.0
var nitro_requested: bool = false

# Gravity / accelerometer tilt state (normalized to G, portrait hardware Y-axis)
var neutral_y_norm: float = 0.0
var last_sensor_vec: Vector3 = Vector3.ZERO
var active_sensor_source: String = "none"
var filtered_steer: float = 0.0
var sensors_available: bool = false

var _calibration_pending: bool = false
var _calibration_samples: int = 0
var _calibration_sum: float = 0.0

# Independent multi-touch tracking by finger index
var _active_touches: Dictionary = {} # finger_index -> "left" | "right"
var _last_right_tap_ms: int = 0
var _ui_button_left: bool = false
var _ui_button_right: bool = false
var _ui_touch_throttle: bool = false
var _ui_touch_brake: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	sensors_available = (OS.get_name() == "Android" or OS.get_name() == "iOS")

func request_calibration() -> void:
	_calibration_pending = true
	_calibration_samples = 0
	_calibration_sum = 0.0

func set_neutral_angle(y_norm: float) -> void:
	neutral_y_norm = y_norm
	_calibration_pending = false
	calibration_completed.emit(neutral_y_norm)

func trigger_nitro() -> void:
	nitro_requested = true

func consume_nitro_request() -> bool:
	if nitro_requested:
		nitro_requested = false
		return true
	return false

func set_virtual_steer_left(pressed: bool) -> void:
	_ui_button_left = pressed

func set_virtual_steer_right(pressed: bool) -> void:
	_ui_button_right = pressed

func set_virtual_throttle(pressed: bool) -> void:
	_ui_touch_throttle = pressed

func set_virtual_brake(pressed: bool) -> void:
	_ui_touch_brake = pressed

func reset_touch_state() -> void:
	_active_touches.clear()
	_ui_button_left = false
	_ui_button_right = false
	_ui_touch_throttle = false
	_ui_touch_brake = false
	nitro_requested = false

func _input(event: InputEvent) -> void:
	# Always release finger tracking even if the release occurs over a UI control
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if not st.pressed:
			_active_touches.erase(st.index)
	if event.is_action_pressed("nitro") and GameState.phase == GameConstants.RunPhase.PLAYING:
		nitro_requested = true

func _unhandled_input(event: InputEvent) -> void:
	# Using _unhandled_input ensures HUD buttons (Pause, Recalibrate, Nitro, Settings)
	# consume their own taps and never conflict with split-screen throttle/brake!
	if GameState.phase != GameConstants.RunPhase.PLAYING:
		return
	var vp_width: float = get_viewport().get_visible_rect().size.x
	var half_x: float = vp_width * 0.5

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			if st.position.x >= half_x:
				_active_touches[st.index] = "right"
				var now: int = Time.get_ticks_msec()
				if now - _last_right_tap_ms <= DOUBLE_TAP_WINDOW_MS:
					nitro_requested = true
					_last_right_tap_ms = 0
				else:
					_last_right_tap_ms = now
			else:
				_active_touches[st.index] = "left"
		else:
			_active_touches.erase(st.index)
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if _active_touches.has(sd.index):
			_active_touches[sd.index] = "right" if sd.position.x >= half_x else "left"

## Pure helper: reads gravity-first (accelerometer fallback) sensor vector.
func _sample_motion_sensor() -> Vector3:
	var g: Vector3 = Input.get_gravity()
	if g.length_squared() > 4.0:
		active_sensor_source = "gravity"
		return g
	var a: Vector3 = Input.get_accelerometer()
	if a.length_squared() > 4.0:
		active_sensor_source = "accelerometer"
		return a
	active_sensor_source = "none"
	return Vector3.ZERO

## Pure static helper for deterministic unit testing of Android landscape axis mapping.
## In SCREEN_LANDSCAPE (top of phone on LEFT): hardware +Y points LEFT.
## Tilting left edge down yields sensor.y < 0 -> steer LEFT (-1.0).
## Tilting right edge down yields sensor.y > 0 -> steer RIGHT (+1.0).
## In SCREEN_REVERSE_LANDSCAPE: sign is inverted so left/right steering stays natural.
static func compute_landscape_tilt_steer(
	sensor_vec: Vector3,
	orientation: int,
	neutral_norm_y: float,
	sensitivity: float,
	deadzone: float,
	invert_tilt: bool = false
) -> float:
	if sensor_vec.length_squared() < 1.0:
		return 0.0
	var orient_sign: float = -1.0 if orientation == DisplayServer.SCREEN_REVERSE_LANDSCAPE else 1.0
	var inv_sign: float = -1.0 if invert_tilt else 1.0
	var y_norm: float = clampf(sensor_vec.y / GRAVITY_MPS2, -1.0, 1.0)
	var delta_norm: float = (y_norm - neutral_norm_y) * orient_sign * inv_sign
	var raw: float = (delta_norm / FULL_TILT_SIN) * sensitivity
	var abs_raw: float = absf(raw)
	if abs_raw <= deadzone:
		return 0.0
	var remapped: float = (abs_raw - deadzone) / maxf(1.0 - deadzone, 0.05)
	return clampf(remapped * signf(raw), -1.0, 1.0)

## Backwards-compatible wrapper used by any legacy callers/tests.
static func compute_steer_from_tilt(tilt_rad: float, neutral_rad: float, sensitivity: float, deadzone: float) -> float:
	var fake_vec: Vector3 = Vector3(cos(tilt_rad) * GRAVITY_MPS2, sin(tilt_rad) * GRAVITY_MPS2, 0.0)
	var neu_y: float = sin(neutral_rad)
	return compute_landscape_tilt_steer(fake_vec, DisplayServer.SCREEN_LANDSCAPE, neu_y, sensitivity, deadzone, false)

func is_braking() -> bool:
	return brake_value > 0.15

func is_throttling() -> bool:
	return throttle_value > 0.15

func _process(delta: float) -> void:
	if GameState.phase != GameConstants.RunPhase.PLAYING:
		steer_value = 0.0
		raw_tilt_steer = 0.0
		throttle_value = 0.0
		brake_value = 0.0
		return

	var control_mode: int = int(SaveManager.get_setting("control_mode", GameConstants.ControlMode.MOTION_SENSOR))
	var sensitivity: float = float(SaveManager.get_setting("tilt_sensitivity", 1.25))
	var deadzone: float = float(SaveManager.get_setting("tilt_deadzone", 0.04))
	var invert_tilt: bool = bool(SaveManager.get_setting("invert_tilt", false))

	var target_steer: float = 0.0

	# Desktop keyboard steering (always works for quick testing)
	var kb_steer: float = Input.get_axis("steer_left", "steer_right")
	if absf(kb_steer) > 0.01:
		target_steer = kb_steer
		raw_tilt_steer = kb_steer
	elif control_mode == GameConstants.ControlMode.MOTION_SENSOR and sensors_available:
		var svec: Vector3 = _sample_motion_sensor()
		last_sensor_vec = svec
		if svec.length_squared() > 4.0:
			var y_norm: float = clampf(svec.y / GRAVITY_MPS2, -1.0, 1.0)
			if _calibration_pending:
				_calibration_sum += y_norm
				_calibration_samples += 1
				if _calibration_samples >= CALIBRATION_SAMPLE_TARGET:
					neutral_y_norm = _calibration_sum / float(_calibration_samples)
					_calibration_pending = false
					calibration_completed.emit(neutral_y_norm)
			var orient: int = DisplayServer.screen_get_orientation()
			target_steer = compute_landscape_tilt_steer(svec, orient, neutral_y_norm, sensitivity, deadzone, invert_tilt)
			raw_tilt_steer = target_steer
	else:
		# On-screen steering buttons fallback
		var btn_dir: float = (1.0 if _ui_button_right else 0.0) - (1.0 if _ui_button_left else 0.0)
		target_steer = btn_dir
		raw_tilt_steer = btn_dir

	# Crisp low-pass smoothing (eliminates hand jitter with zero sluggish lag)
	filtered_steer = lerpf(filtered_steer, target_steer, LOW_PASS_ALPHA)
	steer_value = filtered_steer

	# Split-screen multi-touch + keyboard throttle/brake
	var right_held: bool = _ui_touch_throttle or Input.is_action_pressed("throttle")
	var left_held: bool = _ui_touch_brake or Input.is_action_pressed("brake")
	for side: Variant in _active_touches.values():
		if str(side) == "right":
			right_held = true
		elif str(side) == "left":
			left_held = true

	var target_throttle: float = 1.0 if right_held else 0.0
	var target_brake: float = 1.0 if left_held else 0.0
	throttle_value = lerpf(throttle_value, target_throttle, clampf(delta * 12.0, 0.0, 1.0))
	brake_value = lerpf(brake_value, target_brake, clampf(delta * 14.0, 0.0, 1.0))
