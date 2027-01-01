class_name RiverPath
extends RefCounted
## Continuous deterministic analytical river spline (zero heap allocations, zero chunk seams).
## Generates dramatic winding S-bends in Jungle Tributaries, sweeping curves in Amazon Rapids,
## and organically opens into wide scenic Rainforest Lakes before narrowing back into rivers.

const START_STRAIGHT_DIST: float = 12.0
const START_BLEND_END: float = 52.0
const BIOME_CHUNK_BAND: float = GameConstants.CHUNK_LENGTH * 6.0 # ~576m per biome band in Endless
const BIOME_BLEND_DIST: float = 110.0

static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / maxf(edge1 - edge0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func get_biome_at_z(z: float, mode: int, stage_biome: int) -> int:
	if mode == GameConstants.GameMode.EXPEDITION:
		return stage_biome
	var dist: float = maxf(0.0, -z)
	var band: int = int(floor(dist / BIOME_CHUNK_BAND)) % 3
	return band

static func _base_half_width_for_biome(biome: int) -> float:
	match biome:
		GameConstants.BiomeType.TRIBUTARY: return 13.8
		GameConstants.BiomeType.AMAZON_RIVER: return 19.8
		_: return 32.5

static func _curve_amp_for_biome(biome: int) -> float:
	match biome:
		GameConstants.BiomeType.TRIBUTARY: return 1.24
		GameConstants.BiomeType.AMAZON_RIVER: return 0.96
		_: return 0.54

static func get_river_half_width(z: float, mode: int = GameConstants.GameMode.ENDLESS, stage_biome: int = 0) -> float:
	var dist: float = maxf(0.0, -z)
	if mode == GameConstants.GameMode.EXPEDITION:
		var base_w: float = _base_half_width_for_biome(stage_biome)
		return base_w + sin(dist * 0.019) * 2.2
	var band_f: float = dist / BIOME_CHUNK_BAND
	var idx: int = int(floor(band_f))
	var local_dist: float = dist - float(idx) * BIOME_CHUNK_BAND
	var cur_b: int = idx % 3
	var w_cur: float = _base_half_width_for_biome(cur_b)
	if local_dist > BIOME_CHUNK_BAND - BIOME_BLEND_DIST:
		var nxt_b: int = (idx + 1) % 3
		var w_nxt: float = _base_half_width_for_biome(nxt_b)
		var b_t: float = _smoothstep(BIOME_CHUNK_BAND - BIOME_BLEND_DIST, BIOME_CHUNK_BAND, local_dist)
		w_cur = lerpf(w_cur, w_nxt, b_t)
	return w_cur + sin(dist * 0.021 + 0.7) * 2.4

static func _get_curve_amp(z: float, mode: int, stage_biome: int) -> float:
	var dist: float = maxf(0.0, -z)
	if mode == GameConstants.GameMode.EXPEDITION:
		return _curve_amp_for_biome(stage_biome)
	var idx: int = int(floor(dist / BIOME_CHUNK_BAND))
	var local_dist: float = dist - float(idx) * BIOME_CHUNK_BAND
	var cur_a: float = _curve_amp_for_biome(idx % 3)
	if local_dist > BIOME_CHUNK_BAND - BIOME_BLEND_DIST:
		var nxt_a: float = _curve_amp_for_biome((idx + 1) % 3)
		var b_t: float = _smoothstep(BIOME_CHUNK_BAND - BIOME_BLEND_DIST, BIOME_CHUNK_BAND, local_dist)
		cur_a = lerpf(cur_a, nxt_a, b_t)
	return cur_a

static func get_river_center_x(z: float, mode: int = GameConstants.GameMode.ENDLESS, stage_biome: int = 0) -> float:
	var s: float = maxf(0.0, -z)
	if s <= START_STRAIGHT_DIST:
		return 0.0
	var ramp_in: float = _smoothstep(START_STRAIGHT_DIST, START_BLEND_END, s)
	var amp: float = _get_curve_amp(z, mode, stage_biome)
	# Layered smooth S-bend harmonics so river visibly winds dramatically downrange
	var curve: float = (
		sin((s - START_STRAIGHT_DIST) * 0.0145) * 19.5
		+ sin((s - START_STRAIGHT_DIST) * 0.0310 + 0.9) * 8.2
		+ sin((s - START_STRAIGHT_DIST) * 0.0068 + 2.1) * 11.0
	)
	return curve * ramp_in * amp

static func get_river_tangent(z: float, mode: int = GameConstants.GameMode.ENDLESS, stage_biome: int = 0) -> Vector3:
	# Unit tangent pointing downriver (-Z forward)
	var eps: float = 2.0
	var x0: float = get_river_center_x(z + eps, mode, stage_biome)
	var x1: float = get_river_center_x(z - eps, mode, stage_biome)
	var dx: float = x1 - x0
	var dz: float = -2.0 * eps
	var inv_len: float = 1.0 / sqrt(dx * dx + dz * dz)
	return Vector3(dx * inv_len, 0.0, dz * inv_len)

static func get_river_yaw(z: float, mode: int = GameConstants.GameMode.ENDLESS, stage_biome: int = 0) -> float:
	# Godot forward is -Z; positive yaw rotates counter-clockwise around +Y (turning left toward -X)
	var tan_v: Vector3 = get_river_tangent(z, mode, stage_biome)
	return atan2(-tan_v.x, -tan_v.z)

static func is_island_zone(z: float, mode: int = GameConstants.GameMode.ENDLESS, stage_biome: int = 0) -> bool:
	var hw: float = get_river_half_width(z, mode, stage_biome)
	return hw >= 27.5
