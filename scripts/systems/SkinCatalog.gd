extends RefCounted
class_name SkinCatalog
## Katalog över player-skins (placeholders).
## SaveManager sparar unlock/equip; Player.apply_skin() sätter utseende.

const ORDER: PackedStringArray = ["default", "skin_a", "skin_b"]

const DEFS: Dictionary = {
	"default": {
		"name": "Cyber Runner",
		"description": "Meshy cyber biped (default)",
		"unlock_cost": 0,
		"modulate": Color(1.0, 1.0, 1.0, 1.0),
		"preview_color": Color(0.25, 0.75, 0.95, 1.0),
	},
	"skin_a": {
		"name": "Ember",
		"description": "Warm orange cyber accent",
		"unlock_cost": 50,
		"modulate": Color(1.15, 0.55, 0.25, 1.0),
		"preview_color": Color(1.0, 0.45, 0.15, 1.0),
	},
	"skin_b": {
		"name": "Neon",
		"description": "Lime green cyber accent",
		"unlock_cost": 100,
		"modulate": Color(0.45, 1.1, 0.4, 1.0),
		"preview_color": Color(0.35, 0.95, 0.35, 1.0),
	},
}


static func get_def(skin_id: String) -> Dictionary:
	return DEFS.get(skin_id, {})


static func get_display_name(skin_id: String) -> String:
	return str(get_def(skin_id).get("name", skin_id))


static func get_description(skin_id: String) -> String:
	return str(get_def(skin_id).get("description", ""))


static func get_unlock_cost(skin_id: String) -> int:
	return int(get_def(skin_id).get("unlock_cost", 0))


static func get_modulate(skin_id: String) -> Color:
	var d := get_def(skin_id)
	if d.has("modulate") and d["modulate"] is Color:
		return d["modulate"] as Color
	return Color.WHITE


static func get_preview_color(skin_id: String) -> Color:
	var d := get_def(skin_id)
	if d.has("preview_color") and d["preview_color"] is Color:
		return d["preview_color"] as Color
	return get_modulate(skin_id)
