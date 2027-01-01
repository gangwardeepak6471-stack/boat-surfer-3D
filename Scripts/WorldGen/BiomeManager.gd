class_name BiomeManager
extends RefCounted
## Defines seamless biome transitions across Tributary -> Wide Amazon River -> Open Rainforest Lake.
## Uses vibrant tropical emerald-teal water colors (zero muddy brown/beige look!).

static func get_biome_params(biome: int) -> Dictionary:
	match biome:
		GameConstants.BiomeType.TRIBUTARY:
			return {
				"name": "Jungle Tributary",
				"half_width": 13.8,
				"wave_amp": 0.34,
				"wave_chop": 0.26,
				"current_speed": 3.0,
				"shallow_color": Color(0.08, 0.62, 0.46),
				"deep_color": Color(0.02, 0.28, 0.26),
				"sand_amount": 0.20,
				"fog_density": 0.0028,
				"canopy_overhang": true,
				"lily_pads": false,
				"temples": false,
			}
		GameConstants.BiomeType.AMAZON_RIVER:
			return {
				"name": "Amazon Rapids",
				"half_width": 19.8,
				"wave_amp": 0.56,
				"wave_chop": 0.46,
				"current_speed": 4.8,
				"shallow_color": Color(0.07, 0.60, 0.52),
				"deep_color": Color(0.015, 0.27, 0.35),
				"sand_amount": 0.48,
				"fog_density": 0.0022,
				"canopy_overhang": false,
				"lily_pads": false,
				"temples": false,
			}
		_:
			return {
				"name": "Rainforest Lake",
				"half_width": 32.5,
				"wave_amp": 0.42,
				"wave_chop": 0.26,
				"current_speed": 1.6,
				"shallow_color": Color(0.06, 0.64, 0.56),
				"deep_color": Color(0.01, 0.24, 0.38),
				"sand_amount": 0.34,
				"fog_density": 0.0024,
				"canopy_overhang": false,
				"lily_pads": true,
				"temples": true,
			}

static func get_biome_for_chunk(chunk_index: int, mode: int, stage_biome: int) -> int:
	if mode == GameConstants.GameMode.EXPEDITION:
		return stage_biome
	return (chunk_index / 6) % 3

static func get_weather_for_chunk(chunk_index: int, mode: int, stage_weather: int) -> int:
	if mode == GameConstants.GameMode.EXPEDITION:
		return stage_weather
	return (chunk_index / 9) % 4
