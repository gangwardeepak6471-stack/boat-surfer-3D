extends Node
## Autoload singleton: HapticManager
## Subtle Android vibration feedback for collisions, jumps, nitro boosts, pickups, and braking.

var _last_brake_pulse_ms: int = 0

func _is_enabled() -> bool:
	return bool(SaveManager.get_setting("haptics_enabled", true))

func _vibrate(duration_ms: int, amplitude: float = -1.0) -> void:
	if not _is_enabled():
		return
	if OS.get_name() == "Android" or OS.get_name() == "iOS":
		Input.vibrate_handheld(duration_ms, amplitude)

func pulse_ui_click() -> void:
	_vibrate(10, 0.25)

func pulse_coin() -> void:
	_vibrate(12, 0.22)

func pulse_nitro() -> void:
	_vibrate(45, 0.65)

func pulse_jump() -> void:
	_vibrate(28, 0.45)

func pulse_collision() -> void:
	_vibrate(95, 0.95)

func pulse_brake() -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_brake_pulse_ms < 220:
		return
	_last_brake_pulse_ms = now
	_vibrate(14, 0.2)
