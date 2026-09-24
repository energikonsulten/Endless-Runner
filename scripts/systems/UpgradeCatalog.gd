extends RefCounted
class_name UpgradeCatalog
## Statisk katalog över uppgraderingar: namn, max-nivå, kostnad, effekt-hint.
## Nivåer sparas i SaveManager; effekter appliceras i Game.

## Ordning i shop-UI
const ORDER: PackedStringArray = [
	"run_speed",
	"magnet_duration",
	"shield_duration",
	"coin_value",
	"slower_battery_drain",
	"battery_charge_boost",
	"speedboost_duration",
]

## id -> definition
const DEFS: Dictionary = {
	"run_speed": {
		"name": "Start Speed",
		"description": "+15 base speed per level",
		"max_level": 5,
		"base_cost": 30,
		"cost_per_level": 25,
		"effect_per_level": 15.0, # px/s to base_speed
	},
	"magnet_duration": {
		"name": "Magnet Time",
		"description": "+1.5 s magnet per level",
		"max_level": 5,
		"base_cost": 35,
		"cost_per_level": 30,
		"effect_per_level": 1.5,
	},
	"shield_duration": {
		"name": "Shield Time",
		"description": "+1.5 s shield per level",
		"max_level": 5,
		"base_cost": 35,
		"cost_per_level": 30,
		"effect_per_level": 1.5,
	},
	"coin_value": {
		"name": "Coin Value",
		"description": "+1 coin & score per gold pickup / level",
		"max_level": 5,
		"base_cost": 40,
		"cost_per_level": 35,
		"effect_per_level": 1.0,
	},
	"slower_battery_drain": {
		"name": "Battery Saver",
		"description": "-4% battery drain per level",
		"max_level": 5,
		"base_cost": 45,
		"cost_per_level": 35,
		"effect_per_level": 0.04,
	},
	"battery_charge_boost": {
		"name": "Charge Boost",
		"description": "+0.25 battery charge per pickup / level",
		"max_level": 5,
		"base_cost": 48,
		"cost_per_level": 38,
		"effect_per_level": 0.25,
	},
	"speedboost_duration": {
		"name": "Boost Time",
		"description": "+1 s speedboost per level",
		"max_level": 3,
		"base_cost": 50,
		"cost_per_level": 40,
		"effect_per_level": 1.0,
	},
}


static func get_def(upgrade_id: String) -> Dictionary:
	return DEFS.get(upgrade_id, {})


static func get_display_name(upgrade_id: String) -> String:
	var d := get_def(upgrade_id)
	return str(d.get("name", upgrade_id))


static func get_description(upgrade_id: String) -> String:
	var d := get_def(upgrade_id)
	return str(d.get("description", ""))


static func get_max_level(upgrade_id: String) -> int:
	var d := get_def(upgrade_id)
	return int(d.get("max_level", 5))


## Kostnad för att gå från current_level → current_level+1
static func get_cost(upgrade_id: String, current_level: int) -> int:
	var d := get_def(upgrade_id)
	if d.is_empty():
		return 999999
	var base_cost: int = int(d.get("base_cost", 50))
	var per: int = int(d.get("cost_per_level", 25))
	return base_cost + current_level * per


static func is_maxed(upgrade_id: String, current_level: int) -> bool:
	return current_level >= get_max_level(upgrade_id)


static func effect_per_level(upgrade_id: String) -> float:
	var d := get_def(upgrade_id)
	return float(d.get("effect_per_level", 0.0))
