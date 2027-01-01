class_name WaveField
extends RefCounted
## Real-time deterministic Gerstner wave height, normal, and river current sampler.
## Matches Shaders/amazon_water.gdshader exactly so buoyancy & visual water align 1:1.

var wave_time: float = 0.0
var wave_amplitude: float = 0.55
var wave_choppiness: float = 0.35
var current_speed: float = 3.2
var river_half_width: float = 18.0
var storm_boost: float = 1.0

# Pre-computed normalized wave directions (zero runtime allocations)
const D0X: float = 0.180614
const D0Z: float = 0.983554
const D1X: float = -0.622316
const D1Z: float = 0.782766
const D2X: float = 0.750602
const D2Z: float = 0.660755
const D3X: float = -0.348995
const D3Z: float = -0.937124

const WL0: float = 15.0
const WL1: float = 9.2
const WL2: float = 5.4
const WL3: float = 3.3

const SPD0: float = 1.05
const SPD1: float = 1.25
const SPD2: float = 1.45
const SPD3: float = 1.65

const TWO_PI: float = 6.2831853
const GRAVITY: float = 9.81

func advance(dt: float) -> void:
	wave_time += dt

func set_biome_params(amp: float, chop: float, current: float, half_width: float) -> void:
	wave_amplitude = amp
	wave_choppiness = chop
	current_speed = current
	river_half_width = half_width

func set_storm_factor(storm_01: float) -> void:
	storm_boost = 1.0 + storm_01 * 0.65

func _sample_single_height(wx: float, wz: float, dx: float, dz: float, steep: float, wl: float, spd: float, t: float, amp: float) -> float:
	var k: float = TWO_PI / wl
	var c: float = sqrt(GRAVITY / k) * spd
	var f: float = k * (dx * wx + dz * wz - c * t)
	var a: float = (steep / k) * amp
	return a * sin(f)

func sample_height(wx: float, wz: float) -> float:
	var t: float = wave_time
	var amp: float = wave_amplitude * storm_boost
	var chop: float = wave_choppiness
	var h: float = 0.0
	h += _sample_single_height(wx, wz, D0X, D0Z, 0.24 * chop + 0.14, WL0, SPD0, t, amp)
	h += _sample_single_height(wx, wz, D1X, D1Z, 0.18 * chop + 0.10, WL1, SPD1, t, amp)
	h += _sample_single_height(wx, wz, D2X, D2Z, 0.14 * chop + 0.06, WL2, SPD2, t, amp)
	h += _sample_single_height(wx, wz, D3X, D3Z, 0.10 * chop + 0.04, WL3, SPD3, t, amp)
	return h

func sample_normal(wx: float, wz: float, eps: float = 0.35) -> Vector3:
	var h_c: float = sample_height(wx, wz)
	var h_x: float = sample_height(wx + eps, wz)
	var h_z: float = sample_height(wx, wz + eps)
	var v: Vector3 = Vector3(h_c - h_x, eps, h_c - h_z)
	return v.normalized()

func sample_current_velocity(wx: float, wz: float) -> Vector3:
	# Boats travel along -Z (upstream or downstream visually). We apply a mild flowing push
	# toward -Z in rapids + lateral meander sway in rivers; calmer chop in open lakes.
	var edge_norm: float = clampf(absf(wx) / maxf(river_half_width, 1.0), 0.0, 1.0)
	var center_factor: float = 1.0 - edge_norm * 0.45
	var swirl: float = sin(wz * 0.04 + wave_time * 0.35) * 0.45 * (1.0 - edge_norm)
	return Vector3(swirl, 0.0, -current_speed * center_factor * 0.35)

func get_effective_amplitude() -> float:
	return wave_amplitude * storm_boost
