extends Node
## Autoload singleton: InputManager
## Snappy Android Landscape Gravity-Angle tilt steering (ZERO gyro fight/drift!).
## Uses atan2 on portrait hardware Y-axis vs sqrt(x^2 + z^2) so roll angle is accurate
## regardless of how upright or flat the player holds their phone.
## 15° wrist tilt -> full ±1.0 steer, 0.02 deadzone, pow(1.15) curve, frame-rate independent smoothing.

signal calibration_completed(neutral_deg: float)

const FULL_TILT_DEG: float = 15.0
const DOUBLE_TAP_WINDOW_MS: int = 320
const CALIBRATION_SAMPLE_TARGET: int = 5
const SMOOTH_RATE: float = 18.0 # 1.0 - exp(-18*dt) ~= 0.26 per 60Hz frame (ultra-responsive!)

var steer_value: float = 0.0
var raw_tilt_steer: float = 0.0
var throttle_value: float = 0.0
var brake_value: float = 0.0
var nitro_requested: bool = false

# Gravity tilt calibration state (in degrees)
var neutral_angle_deg: float = 0.0
var current_angle_deg: float = 0.0
var last_sensor_vec: Vector3 = Vector3.ZERO
var active_sensor_source: String = "none"
var filtered_steer: float = 0.0
var sensors_available: bool = false

var _calibration_pending: bool = false
var _calibration_samples: int = 0
var _calibration_sum: float = 0.0

# Independent multi-touch tracking by finger index
var _active_touches: Dictionary = {}
var _last_right_tap_ms: int = 0
var _ui_button_left: bool = false
var _ui_button_right: bool = false
var _ui_touch_throttle: bool = false
var _ui_touch_brake: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	sensors_available = (OS.get_name() == "Android" or OS.get_name() == "iOS")

func request_calibration() -> void:
	# Instant capture if a valid sensor sample already exists; else average first 5 valid samples.
	if last_sensor_vec.length_squared() >= 1.0:
		var orient: int = DisplayServer.screen_get_orientation()
		neutral_angle_deg = compute_roll_angle_deg(last_sensor_vec, orient)
		_calibration_pending = false
		calibration_completed.emit(neutral_angle_deg)
	else:
		_calibration_pending = true
		_calibration_samples = 0
		_calibration_sum = 0.0

func set_neutral_angle(angle_deg: float) -> void:
	neutral_angle_deg = angle_deg
	_calibration_pending = false
	calibration_completed.emit(neutral_angle_deg)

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
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if not st.pressed:
			_active_touches.erase(st.index)
	if event.is_action_pressed("nitro") and GameState.phase == GameConstants.RunPhase.PLAYING:
		nitro_requested = true

func _unhandled_input(event: InputEvent) -> void:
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

func _sample_motion_sensor() -> Vector3:
	var g: Vector3 = Input.get_gravity()
	if g.length_squared() >= 1.0:
		active_sensor_source = "gravity"
		return g
	var a: Vector3 = Input.get_accelerometer()
	if a.length_squared() >= 1.0:
		active_sensor_source = "accelerometer"
		return a
	active_sensor_source = "none"
	return Vector3.ZERO

## Pure helper: computes exact Android landscape roll angle in degrees using atan2.
## SCREEN_LANDSCAPE: hardware +Y points LEFT; tilting left edge down yields y < 0 (negative deg -> LEFT).
## SCREEN_REVERSE_LANDSCAPE: flipped 180°, so Y sign is negated automatically.
static func compute_roll_angle_deg(sensor_vec: Vector3, orientation: int) -> float:
	if sensor_vec.length_squared() < 1.0:
		return 0.0
	var orient_sign: float = -1.0 if orientation == DisplayServer.SCREEN_REVERSE_LANDSCAPE else 1.0
	var planar_g: float = maxf(1.5, sqrt(sensor_vec.x * sensor_vec.x + sensor_vec.z * sensor_vec.z))
	return rad_to_deg(atan2(sensor_vec.y * orient_sign, planar_g))

## Pure helper: maps gravity tilt angle to snappy ±1.0 steering with 15° full deflection,
## 0.02 deadzone, and responsive sign(x) * pow(|x|, 1.15) curve.
static func compute_landscape_tilt_steer(
	sensor_vec: Vector3,
	orientation: int,
	neutral_deg: float,
	sensitivity: float,
	deadzone: float,
	invert_tilt: bool = false
) -> float:
	if sensor_vec.length_squared() < 1.0:
		return 0.0
	var deg: float = compute_roll_angle_deg(sensor_vec, orientation)
	var inv_sign: float = -1.0 if invert_tilt else 1.0
	var raw: float = ((deg - neutral_deg) / FULL_TILT_DEG) * sensitivity * inv_sign
	var abs_raw: float = absf(raw)
	if abs_raw <= deadzone:
		return 0.0
	var norm: float = clampf((abs_raw - deadzone) / maxf(1.0 - deadzone, 0.05), 0.0, 1.0)
	var curved: float = pow(norm, 1.15)
	return clampf(curved * signf(raw), -1.0, 1.0)

static func compute_steer_from_tilt(tilt_rad: float, neutral_rad: float, sensitivity: float, deadzone: float) -> float:
	var fake_vec: Vector3 = Vector3(cos(tilt_rad) * 9.81, sin(tilt_rad) * 9.81, 0.0)
	return compute_landscape_tilt_steer(fake_vec, DisplayServer.SCREEN_LANDSCAPE, rad_to_deg(neutral_rad), sensitivity, deadzone, false)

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
	var deadzone: float = float(SaveManager.get_setting("tilt_deadzone", 0.02))
	var invert_tilt: bool = bool(SaveManager.get_setting("invert_tilt", false))

	var target_steer: float = 0.0
	var kb_steer: float = Input.get_axis("steer_left", "steer_right")
	if absf(kb_steer) > 0.01:
		target_steer = kb_steer
		raw_tilt_steer = kb_steer
	elif control_mode == GameConstants.ControlMode.MOTION_SENSOR and sensors_available:
		var svec: Vector3 = _sample_motion_sensor()
		last_sensor_vec = svec
		if svec.length_squared() >= 1.0:
			var orient: int = DisplayServer.screen_get_orientation()
			current_angle_deg = compute_roll_angle_deg(svec, orient)
			if _calibration_pending:
				_calibration_sum += current_angle_deg
				_calibration_samples += 1
				if _calibration_samples >= CALIBRATION_SAMPLE_TARGET:
					neutral_angle_deg = _calibration_sum / float(_calibration_samples)
					_calibration_pending = false
					calibration_completed.emit(neutral_angle_deg)
			target_steer = compute_landscape_tilt_steer(svec, orient, neutral_angle_deg, sensitivity, deadzone, invert_tilt)
			raw_tilt_steer = target_steer
	else:
		var btn_dir: float = (1.0 if _ui_button_right else 0.0) - (1.0 if _ui_button_left else 0.0)
		target_steer = btn_dir
		raw_tilt_steer = btn_dir

	# Frame-rate independent low-latency smoothing (~0.26 at 60Hz, snappy zero lag)
	var smooth_alpha: float = clampf(1.0 - exp(-SMOOTH_RATE * maxf(delta, 0.001)), 0.05, 1.0)
	filtered_steer = lerpf(filtered_steer, target_steer, smooth_alpha)
	steer_value = filtered_steer

	var right_held: bool = _ui_touch_throttle or Input.is_action_pressed("throttle")
	var left_held: bool = _ui_touch_brake or Input.is_action_pressed("brake")
	for side: Variant in _active_touches.values():
		if str(side) == "right":
			right_held = true
		elif str(side) == "left":
			left_held = true

	throttle_value = lerpf(throttle_value, 1.0 if right_held else 0.0, clampf(delta * 14.0, 0.0, 1.0))
	brake_value = lerpf(brake_value, 1.0 if left_held else 0.0, clampf(delta * 16.0, 0.0, 1.0))
