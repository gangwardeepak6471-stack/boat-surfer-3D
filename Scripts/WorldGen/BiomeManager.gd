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
				"shallow_color": Color(0.075, 0.16, 0.09),
				"deep_color": Color(0.03, 0.09, 0.05),
				"sand_amount": 0.22,
				"fog_density": 0.0028,
				"canopy_overhang": true,
				"lily_pads": false,
				"temples": false,
			}
		GameConstants.BiomeType.AMAZON_RIVER:
			return {
				"name": "Amazon Rapids",
				"half_width": 19.8,
				"wave_amp": 0.48,
				"wave_chop": 0.40,
				"current_speed": 4.2,
				"shallow_color": Color(0.085, 0.17, 0.10),
				"deep_color": Color(0.03, 0.10, 0.06),
				"sand_amount": 0.42,
				"fog_density": 0.0022,
				"canopy_overhang": false,
				"lily_pads": false,
				"temples": false,
			}
		_:
			return {
				"name": "Rainforest Lake",
				"half_width": 32.5,
				"wave_amp": 0.36,
				"wave_chop": 0.22,
				"current_speed": 1.4,
				"shallow_color": Color(0.065, 0.15, 0.11),
				"deep_color": Color(0.025, 0.08, 0.07),
				"sand_amount": 0.30,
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
