class_name GameConstants
extends RefCounted
## Shared enums, physics layers, biome definitions, and gameplay constants.

enum GameMode {
	ENDLESS,
	EXPEDITION,
}

enum RunPhase {
	BOOT,
	MENU,
	GARAGE,
	PLAYING,
	PAUSED,
	REVIVE_PROMPT,
	GAME_OVER,
}

enum BiomeType {
	TRIBUTARY = 0,   # Narrow winding jungle tributary with mossy cliffs & overhanging canopy
	AMAZON_RIVER = 1,# Wide rushing river stretch with rapids, waterfalls & sandbars
	OPEN_LAKE = 2,   # Expansive misty rainforest lake with lily pads & ruined temple islands
}

enum TimeOfDay {
	SUNRISE = 0,
	TROPICAL_NOON = 1,
	AMBER_SUNSET = 2,
	RAINFOREST_STORM = 3,
}

enum GraphicsTier {
	LOW = 0,
	MEDIUM = 1,
	HIGH = 2,
	ULTRA = 3,
}

enum ObstacleType {
	FLOATING_LOG = 0,
	JAGGED_ROCK = 1,
	WOODEN_BRIDGE = 2,
	WHIRLPOOL = 3,
	WATERFALL_RAMP = 4,
	PATROL_BARGE = 5,
	CAIMAN = 6,
	JUMPING_FISH = 7,
}

enum PickupType {
	COIN = 0,
	NITRO = 1,
	SHIELD = 2,
	MAGNET = 3,
	SCORE_MULTIPLIER = 4,
	RELIC = 5,
}

enum ControlMode {
	MOTION_SENSOR = 0,
	TOUCH_BUTTONS = 1,
}

# 3D Physics layer bitmasks (1-indexed layers in project.godot)
const LAYER_WORLD: int = 1
const LAYER_BOAT: int = 2
const LAYER_OBSTACLE: int = 4
const LAYER_PICKUP: int = 8
const LAYER_RAMP: int = 16
const LAYER_TRIGGER: int = 32

# Chunk streaming & world constants
const CHUNK_LENGTH: float = 96.0
const CHUNKS_AHEAD: int = 5
const CHUNKS_BEHIND: int = 2
const TIME_SLICE_BUDGET_ITEMS: int = 8
const WATER_LEVEL_Y: float = 0.0
const MAX_DELTA_TIME: float = 0.05

# Boat & nitro defaults
const NITRO_MAX: float = 100.0
const NITRO_MIN_ACTIVATE: float = 30.0
const NITRO_DRAIN_PER_SEC: float = 32.0
const NITRO_SPEED_MULT: float = 1.48
const NITRO_ACCEL_MULT: float = 1.75
const NEAR_MISS_DISTANCE: float = 4.2
const NEAR_MISS_COOLDOWN: float = 0.9
const COMBO_TIMEOUT: float = 4.5
const SHIELD_DURATION: float = 10.0
const MAGNET_DURATION: float = 12.0
const MULTIPLIER_DURATION: float = 14.0
const MAGNET_RADIUS: float = 18.0
const REVIVE_INVULN_TIME: float = 2.8

# Expedition stages: total 6 curated stages
const EXPEDITION_STAGES: Array[Dictionary] = [
	{"id": 1, "name": "Canopy Creek", "distance": 1200.0, "relics": 3, "biome": BiomeType.TRIBUTARY, "weather": TimeOfDay.SUNRISE, "reward": 250},
	{"id": 2, "name": "Emerald Rapids", "distance": 1800.0, "relics": 4, "biome": BiomeType.AMAZON_RIVER, "weather": TimeOfDay.TROPICAL_NOON, "reward": 400},
	{"id": 3, "name": "Sunken Temple Lake", "distance": 2400.0, "relics": 5, "biome": BiomeType.OPEN_LAKE, "weather": TimeOfDay.AMBER_SUNSET, "reward": 600},
	{"id": 4, "name": "Monsoon Gorge", "distance": 2800.0, "relics": 5, "biome": BiomeType.TRIBUTARY, "weather": TimeOfDay.RAINFOREST_STORM, "reward": 800},
	{"id": 5, "name": "Thunder Falls", "distance": 3400.0, "relics": 6, "biome": BiomeType.AMAZON_RIVER, "weather": TimeOfDay.RAINFOREST_STORM, "reward": 1100},
	{"id": 6, "name": "Heart of the Amazon", "distance": 4200.0, "relics": 8, "biome": BiomeType.OPEN_LAKE, "weather": TimeOfDay.SUNRISE, "reward": 1600},
]
