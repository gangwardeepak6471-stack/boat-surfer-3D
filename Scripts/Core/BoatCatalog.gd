class_name BoatCatalog
extends RefCounted
## Definitions for 5 distinct unlockable boats and their upgrade scaling.

const MAX_UPGRADE_LEVEL: int = 5
const UPGRADE_KEYS: Array[String] = ["engine", "rudder", "nitro", "hull"]

const BOATS: Array[Dictionary] = [
	{
		"id": "wooden_skiff",
		"name": "Wooden Skiff",
		"desc": "Agile river classic carved from Amazon teak.",
		"price": 0,
		"iap_only": false,
		"hull_style": 0,
		"primary_color": Color(0.95, 0.40, 0.12),
		"accent_color": Color(0.12, 0.78, 0.80),
		"top_speed": 30.0,
		"acceleration": 18.0,
		"handling": 1.05,
		"hull_durability": 2,
		"length": 4.4,
		"beam": 1.85,
		"nitro_capacity": 100.0,
	},
	{
		"id": "jungle_jet",
		"name": "Jungle Jet-Boat",
		"desc": "Twin-impeller scout tuned for tight tributary bends.",
		"price": 1200,
		"iap_only": false,
		"hull_style": 1,
		"primary_color": Color(0.94, 0.36, 0.12),
		"accent_color": Color(0.12, 0.16, 0.19),
		"top_speed": 35.5,
		"acceleration": 23.0,
		"handling": 1.28,
		"hull_durability": 2,
		"length": 4.8,
		"beam": 2.0,
		"nitro_capacity": 115.0,
	},
	{
		"id": "speed_hydroplane",
		"name": "Speed Hydroplane",
		"desc": "Featherweight racing hull that skims wave crests.",
		"price": 3200,
		"iap_only": false,
		"hull_style": 2,
		"primary_color": Color(0.08, 0.74, 0.92),
		"accent_color": Color(0.98, 0.98, 0.98),
		"top_speed": 42.0,
		"acceleration": 27.5,
		"handling": 1.22,
		"hull_durability": 2,
		"length": 5.3,
		"beam": 2.35,
		"nitro_capacity": 125.0,
	},
	{
		"id": "armored_explorer",
		"name": "Armored Explorer",
		"desc": "Reinforced expedition gunboat built to smash hazards.",
		"price": 6000,
		"iap_only": false,
		"hull_style": 3,
		"primary_color": Color(0.24, 0.42, 0.27),
		"accent_color": Color(0.92, 0.62, 0.12),
		"top_speed": 37.5,
		"acceleration": 21.5,
		"handling": 0.98,
		"hull_durability": 4,
		"length": 5.6,
		"beam": 2.45,
		"nitro_capacity": 130.0,
	},
	{
		"id": "hyper_catamaran",
		"name": "Hyper-Catamaran",
		"desc": "Twin-hull carbon apex racer. Available via coins or Pro Bundle.",
		"price": 12000,
		"iap_only": false,
		"bundle_included": true,
		"hull_style": 4,
		"primary_color": Color(0.96, 0.16, 0.26),
		"accent_color": Color(1.0, 0.84, 0.24),
		"top_speed": 47.0,
		"acceleration": 31.0,
		"handling": 1.38,
		"hull_durability": 3,
		"length": 5.8,
		"beam": 2.75,
		"nitro_capacity": 150.0,
	},
]

static func get_boat(boat_id: String) -> Dictionary:
	for boat: Dictionary in BOATS:
		if str(boat["id"]) == boat_id:
			return boat
	return BOATS[0]

static func get_boat_index(boat_id: String) -> int:
	for i: int in range(BOATS.size()):
		if str(BOATS[i]["id"]) == boat_id:
			return i
	return 0

static func get_upgrade_cost(current_level: int) -> int:
	if current_level >= MAX_UPGRADE_LEVEL:
		return 0
	return 250 * (current_level + 1) * (current_level + 1)

static func compute_effective_stats(boat_id: String, upgrades: Dictionary) -> Dictionary:
	var base: Dictionary = get_boat(boat_id)
	var eng_lvl: int = int(upgrades.get("engine", 0))
	var rud_lvl: int = int(upgrades.get("rudder", 0))
	var nit_lvl: int = int(upgrades.get("nitro", 0))
	var hul_lvl: int = int(upgrades.get("hull", 0))

	return {
		"id": base["id"],
		"name": base["name"],
		"hull_style": base["hull_style"],
		"primary_color": base["primary_color"],
		"accent_color": base["accent_color"],
		"length": float(base["length"]),
		"beam": float(base["beam"]),
		"top_speed": float(base["top_speed"]) + float(eng_lvl) * 2.1,
		"acceleration": float(base["acceleration"]) + float(eng_lvl) * 1.65,
		"handling": float(base["handling"]) + float(rud_lvl) * 0.085,
		"nitro_capacity": float(base["nitro_capacity"]) + float(nit_lvl) * 15.0,
		"hull_durability": int(base["hull_durability"]) + (1 if hul_lvl >= 2 else 0) + (1 if hul_lvl >= 5 else 0),
		"damage_reduction": float(hul_lvl) * 0.08,
	}
