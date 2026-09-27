extends Node
## Autoload: achievements + lifetime stats.
## Sparar via SaveManager. Visar toast vid upplåsning.

signal achievement_unlocked(id: String, title: String)

## id -> { title, description, stat, target }
const DEFS: Dictionary = {
	"first_coin": {
		"title": "First Coin",
		"description": "Collect your first coin",
		"stat": "coins_collected",
		"target": 1,
	},
	"coins_100": {
		"title": "Coin Collector",
		"description": "Collect 100 coins total",
		"stat": "coins_collected",
		"target": 100,
	},
	"coins_500": {
		"title": "Gold Digger",
		"description": "Collect 500 coins total",
		"stat": "coins_collected",
		"target": 500,
	},
	"level_5": {
		"title": "Halfway Heat",
		"description": "Reach level 5",
		"stat": "max_level",
		"target": 5,
	},
	"level_10": {
		"title": "Ten Strong",
		"description": "Reach level 10",
		"stat": "max_level",
		"target": 10,
	},
	"level_15": {
		"title": "Top Speed",
		"description": "Reach level 15",
		"stat": "max_level",
		"target": 15,
	},
	"deaths_1": {
		"title": "First Fall",
		"description": "Die once",
		"stat": "deaths",
		"target": 1,
	},
	"deaths_10": {
		"title": "Ten Strikes",
		"description": "Die 10 times",
		"stat": "deaths",
		"target": 10,
	},
	"magnet_5": {
		"title": "Magnet Man",
		"description": "Activate magnet 5 times",
		"stat": "magnets_used",
		"target": 5,
	},
	"shield_5": {
		"title": "Guardian Angel",
		"description": "Activate shield 5 times",
		"stat": "shields_used",
		"target": 5,
	},
	"double_3": {
		"title": "Double Up",
		"description": "Activate 2x coins 3 times",
		"stat": "doubles_used",
		"target": 3,
	},
	"distance_5000": {
		"title": "Long Distance",
		"description": "Run 5000 distance units total",
		"stat": "distance_total",
		"target": 5000,
	},
	"score_1000": {
		"title": "Four Digits",
		"description": "Score at least 1000 points in one run",
		"stat": "best_score",
		"target": 1000,
	},
}

const ORDER: PackedStringArray = [
	"first_coin", "coins_100", "coins_500",
	"level_5", "level_10", "level_15",
	"deaths_1", "deaths_10",
	"magnet_5", "shield_5", "double_3",
	"distance_5000", "score_1000",
]

## Lifetime stats (synkas till SaveManager)
var stats: Dictionary = {}

## id -> true om upplåst
var unlocked: Dictionary = {}

var _toast_layer: CanvasLayer
var _toast_label: Label
var _toast_tween: Tween
var _queue: Array[String] = []
var _toast_busy: bool = false


func _ready() -> void:
	_reset_stats()
	_load_from_save()
	_build_toast()
	# Vänta en frame så SaveManager hunnit load om order byts
	call_deferred("_sync_from_save_manager")
	Log.p("[AchievementManager] redo — unlocked=", unlocked.size())


func _sync_from_save_manager() -> void:
	_load_from_save()
	_evaluate_all()


# ===========================================================================
# Event API (anropas från Game)
# ===========================================================================

func report_coins_gained(amount: int) -> void:
	if amount <= 0:
		return
	_add_stat("coins_collected", amount)
	_check_stat_achievements("coins_collected")


func report_death() -> void:
	_add_stat("deaths", 1)
	_check_stat_achievements("deaths")


func report_level_reached(level: int) -> void:
	if level > int(stats.get("max_level", 0)):
		stats["max_level"] = level
		_persist_stats()
	_check_stat_achievements("max_level")


func report_powerup(type: int) -> void:
	# PowerUp.Type: MAGNET=0 SHIELD=1 DOUBLE=2 EXTRA_LIFE=3
	match type:
		0:
			_add_stat("magnets_used", 1)
			_check_stat_achievements("magnets_used")
		1:
			_add_stat("shields_used", 1)
			_check_stat_achievements("shields_used")
		2:
			_add_stat("doubles_used", 1)
			_check_stat_achievements("doubles_used")
		_:
			pass


func report_distance_scrolled(total_display_units: float) -> void:
	## display units = distance_traveled / 10 från Game
	var d: int = int(total_display_units)
	if d > int(stats.get("distance_total", 0)):
		# Vi spårar max under run + summerar per run vid död bättre —
		# här: lifetime sum uppdateras vid död via report_run_end
		pass


func report_run_end(score: int, distance_display: float) -> void:
	if score > int(stats.get("best_score", 0)):
		stats["best_score"] = score
	stats["distance_total"] = int(stats.get("distance_total", 0)) + int(distance_display)
	_persist_stats()
	_check_stat_achievements("best_score")
	_check_stat_achievements("distance_total")


# ===========================================================================
# Queries
# ===========================================================================

func is_unlocked(id: String) -> bool:
	return bool(unlocked.get(id, false))


func get_def(id: String) -> Dictionary:
	return DEFS.get(id, {})


func get_progress(id: String) -> int:
	var d := get_def(id)
	if d.is_empty():
		return 0
	return int(stats.get(str(d.get("stat", "")), 0))


func get_target(id: String) -> int:
	var d := get_def(id)
	return int(d.get("target", 1))


func get_all_ids() -> PackedStringArray:
	return ORDER


# ===========================================================================
# Unlock logic
# ===========================================================================

func _add_stat(key: String, amount: int) -> void:
	stats[key] = int(stats.get(key, 0)) + amount
	_persist_stats()


func _check_stat_achievements(stat_key: String) -> void:
	for id in ORDER:
		var d: Dictionary = DEFS[id]
		if str(d.get("stat", "")) != stat_key:
			continue
		if is_unlocked(id):
			continue
		var target: int = int(d.get("target", 1))
		var val: int = int(stats.get(stat_key, 0))
		if val >= target:
			_unlock(id)


func _evaluate_all() -> void:
	for id in ORDER:
		if is_unlocked(id):
			continue
		var d: Dictionary = DEFS[id]
		var stat_key: String = str(d.get("stat", ""))
		var target: int = int(d.get("target", 1))
		if int(stats.get(stat_key, 0)) >= target:
			_unlock(id)


func _unlock(id: String) -> void:
	if is_unlocked(id) or not DEFS.has(id):
		return
	unlocked[id] = true
	_persist_unlocks()
	var title: String = str(DEFS[id].get("title", id))
	achievement_unlocked.emit(id, title)
	_enqueue_toast(id)
	Log.p("[AchievementManager] UNLOCKED: ", id, " — ", title)


# ===========================================================================
# Persist via SaveManager
# ===========================================================================

func _load_from_save() -> void:
	var sm := _sm()
	if sm == null:
		return
	if "achievement_stats" in sm and sm.achievement_stats is Dictionary:
		stats = (sm.achievement_stats as Dictionary).duplicate()
	if "achievements_unlocked" in sm:
		var arr = sm.achievements_unlocked
		unlocked.clear()
		if arr is PackedStringArray:
			for id in arr:
				unlocked[str(id)] = true
		elif arr is Array:
			for id in arr:
				unlocked[str(id)] = true


func _persist_stats() -> void:
	var sm := _sm()
	if sm and sm.has_method("set_achievement_stats"):
		sm.set_achievement_stats(stats)
	elif sm and "achievement_stats" in sm:
		sm.achievement_stats = stats.duplicate()
		if sm.has_method("save_game"):
			sm.save_game()


func _persist_unlocks() -> void:
	var sm := _sm()
	var ids: PackedStringArray = PackedStringArray()
	for id in unlocked.keys():
		if unlocked[id]:
			ids.append(str(id))
	if sm and sm.has_method("set_achievements_unlocked"):
		sm.set_achievements_unlocked(ids)
	elif sm and "achievements_unlocked" in sm:
		sm.achievements_unlocked = ids
		if sm.has_method("save_game"):
			sm.save_game()


func _sm() -> Node:
	return get_node_or_null("/root/SaveManager")


func _reset_stats() -> void:
	stats = {
		"coins_collected": 0,
		"deaths": 0,
		"max_level": 1,
		"magnets_used": 0,
		"shields_used": 0,
		"doubles_used": 0,
		"distance_total": 0,
		"best_score": 0,
	}
	unlocked.clear()


# ===========================================================================
# Toast UI
# ===========================================================================

func _build_toast() -> void:
	_toast_layer = CanvasLayer.new()
	_toast_layer.layer = 100
	_toast_layer.name = "AchievementToast"
	add_child(_toast_layer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 22)
	_toast_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	_toast_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_toast_label.add_theme_constant_override("shadow_offset_x", 2)
	_toast_label.add_theme_constant_override("shadow_offset_y", 2)
	_toast_label.text = ""
	panel.add_child(_toast_label)
	_toast_layer.visible = false


func _enqueue_toast(id: String) -> void:
	_queue.append(id)
	if not _toast_busy:
		_pump_toast()


func _pump_toast() -> void:
	if _queue.is_empty():
		_toast_busy = false
		if _toast_layer:
			_toast_layer.visible = false
		return
	_toast_busy = true
	var id: String = _queue.pop_front()
	var d: Dictionary = DEFS.get(id, {})
	var title: String = str(d.get("title", id))
	var desc: String = str(d.get("description", ""))
	if _toast_label:
		_toast_label.text = "ACHIEVEMENT\n%s\n%s" % [title, desc]
	if _toast_layer:
		_toast_layer.visible = true
	if _toast_label:
		_toast_label.modulate.a = 0.0
	if _toast_tween and is_instance_valid(_toast_tween):
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_label, "modulate:a", 1.0, 0.25)
	_toast_tween.tween_interval(2.2)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(_pump_toast)
