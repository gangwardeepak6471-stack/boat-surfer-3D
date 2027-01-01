extends Node
## Autoload singleton: InputManager
## Mobile Motion Sensor Fusion (Gyroscope + Accelerometer/Gravity complementary filter + low-pass)
## + Split-screen Touch Controls (Right half = Throttle / Double-tap Nitro, Left half = Brake/Reverse)
## + Optional on-screen steering buttons + Desktop keyboard fallback.

signal calibration_completed(neutral_angle: float)

const COMPLEMENTARY_ALPHA: float = 0.94
const LOW_PASS_ALPHA: float = 0.22
const DOUBLE_TAP_WINDOW_MS: int = 320

var steer_value: float = 0.0
var throttle_value: float = 0.0
var brake_value: float = 0.0
var nitro_requested: bool = false

# Motion fusion state
var neutral_roll_rad: float = 0.0
var fused_roll_rad: float = 0.0
var filtered_steer: float = 0.0
var sensors_available: bool = false
var _calibration_pending: bool = false
var _calibration_samples: int = 0
var _calibration_sum: float = 0.0

# Split touch tracking
var _active_touches: Dictionary = {} # finger_id -> "left" | "right"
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

func set_neutral_angle(angle_rad: float) -> void:
	neutral_roll_rad = angle_rad
	_calibration_pending = false
	calibration_completed.emit(neutral_roll_rad)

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
	if GameState.phase != GameConstants.RunPhase.PLAYING:
		return
	var vp_width: float = get_viewport().get_visible_rect().size.x
	var half_x: float = vp_width * 0.5

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			# Ignore top strip (HUD pause button area)
			if st.position.y < 84.0:
				return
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

	if event.is_action_pressed("nitro"):
		nitro_requested = true

## Exposed static pure helper for deterministic unit testing of sensor fusion + deadzone curve.
static func compute_steer_from_tilt(tilt_rad: float, neutral_rad: float, sensitivity: float, deadzone: float) -> float:
	var raw: float = (tilt_rad - neutral_rad) * sensitivity
	var abs_raw: float = absf(raw)
	if abs_raw <= deadzone:
		return 0.0
	var remapped: float = (abs_raw - deadzone) / maxf(1.0 - deadzone, 0.05)
	return clampf(remapped * signf(raw), -1.0, 1.0)

func _compute_motion_roll(delta: float) -> float:
	var accel: Vector3 = Input.get_gravity()
	if accel.length_squared() < 1.0:
		accel = Input.get_accelerometer()
	var gyro: Vector3 = Input.get_gyroscope()

	# Handle sensor_landscape flip sign cleanly
	var orient: int = DisplayServer.screen_get_orientation()
	var flip: float = -1.0 if orient == DisplayServer.SCREEN_REVERSE_LANDSCAPE else 1.0

	var accel_roll: float = 0.0
	if accel.length_squared() > 1.0:
		accel_roll = atan2(accel.y * flip, maxf(0.15, absf(accel.x) + absf(accel.z) * 0.35))
	var gyro_rate: float = gyro.x * flip

	fused_roll_rad = COMPLEMENTARY_ALPHA * (fused_roll_rad + gyro_rate * delta) + (1.0 - COMPLEMENTARY_ALPHA) * accel_roll
	return fused_roll_rad

func _process(delta: float) -> void:
	if GameState.phase != GameConstants.RunPhase.PLAYING:
		steer_value = 0.0
		throttle_value = 0.0
		brake_value = 0.0
		return

	var control_mode: int = int(SaveManager.get_setting("control_mode", GameConstants.ControlMode.MOTION_SENSOR))
	var sensitivity: float = float(SaveManager.get_setting("tilt_sensitivity", 1.25))
	var deadzone: float = float(SaveManager.get_setting("tilt_deadzone", 0.06))

	var target_steer: float = 0.0

	# Desktop keyboard override/fallback
	var kb_steer: float = Input.get_axis("steer_left", "steer_right")
	if absf(kb_steer) > 0.01:
		target_steer = kb_steer
	elif control_mode == GameConstants.ControlMode.MOTION_SENSOR and sensors_available:
		var roll: float = _compute_motion_roll(minf(delta, 0.05))
		if _calibration_pending:
			_calibration_sum += roll
			_calibration_samples += 1
			if _calibration_samples >= 12:
				neutral_roll_rad = _calibration_sum / float(_calibration_samples)
				_calibration_pending = false
				calibration_completed.emit(neutral_roll_rad)
		target_steer = compute_steer_from_tilt(roll, neutral_roll_rad, sensitivity, deadzone)
	else:
		# On-screen steering buttons fallback
		var btn_dir: float = (1.0 if _ui_button_right else 0.0) - (1.0 if _ui_button_left else 0.0)
		target_steer = btn_dir

	# Low-pass smoothing filter to eliminate hand jitter
	filtered_steer = lerpf(filtered_steer, target_steer, LOW_PASS_ALPHA)
	steer_value = filtered_steer

	# Split-screen touch + keyboard throttle/brake
	var right_held: bool = _ui_touch_throttle or Input.is_action_pressed("throttle")
	var left_held: bool = _ui_touch_brake or Input.is_action_pressed("brake")
	for side: Variant in _active_touches.values():
		if str(side) == "right":
			right_held = true
		elif str(side) == "left":
			left_held = true

	var target_throttle: float = 1.0 if right_held else 0.0
	var target_brake: float = 1.0 if left_held else 0.0
	throttle_value = lerpf(throttle_value, target_throttle, clampf(delta * 10.0, 0.0, 1.0))
	brake_value = lerpf(brake_value, target_brake, clampf(delta * 12.0, 0.0, 1.0))
