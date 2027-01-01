class_name BiomeManager
extends RefCounted
## Defines seamless biome transitions across Tributary -> Wide Amazon River -> Open Rainforest Lake.

static func get_biome_params(biome: int) -> Dictionary:
	match biome:
		GameConstants.BiomeType.TRIBUTARY:
			return {
				"name": "Jungle Tributary",
				"half_width": 13.5,
				"wave_amp": 0.36,
				"wave_chop": 0.25,
				"current_speed": 2.9,
				"shallow_color": Color(0.10, 0.38, 0.22),
				"deep_color": Color(0.03, 0.14, 0.15),
				"sand_amount": 0.15,
				"fog_density": 0.0085,
				"canopy_overhang": true,
				"lily_pads": false,
				"temples": false,
			}
		GameConstants.BiomeType.AMAZON_RIVER:
			return {
				"name": "Amazon Rapids",
				"half_width": 19.5,
				"wave_amp": 0.62,
				"wave_chop": 0.48,
				"current_speed": 4.8,
				"shallow_color": Color(0.14, 0.44, 0.29),
				"deep_color": Color(0.03, 0.17, 0.22),
				"sand_amount": 0.48,
				"fog_density": 0.0052,
				"canopy_overhang": false,
				"lily_pads": false,
				"temples": false,
			}
		_:
			return {
				"name": "Rainforest Lake",
				"half_width": 29.0,
				"wave_amp": 0.46,
				"wave_chop": 0.28,
				"current_speed": 1.6,
				"shallow_color": Color(0.11, 0.47, 0.38),
				"deep_color": Color(0.02, 0.15, 0.24),
				"sand_amount": 0.32,
				"fog_density": 0.0064,
				"canopy_overhang": false,
				"lily_pads": true,
				"temples": true,
			}

static func get_biome_for_chunk(chunk_index: int, mode: int, stage_biome: int) -> int:
	if mode == GameConstants.GameMode.EXPEDITION:
		return stage_biome
	# Endless Surf smoothly rotates biome every 6 chunks (~576m)
	var band: int = (chunk_index / 6) % 3
	return band

static func get_weather_for_chunk(chunk_index: int, mode: int, stage_weather: int) -> int:
	if mode == GameConstants.GameMode.EXPEDITION:
		return stage_weather
	# Endless Surf shifts time of day every 9 chunks (~864m)
	return (chunk_index / 9) % 4
