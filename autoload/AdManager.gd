extends Node
## Autoload: AdMob interstitial + rewarded.
##
## Standardläge: MOCK (simulerar annonser med kort delay).
## Fungerar i editor / desktop utan native plugin.
##
## Inför release på Android:
##   1. Installera Poing Studios Godot AdMob (rekommenderat Godot 4-plugin)
##      https://github.com/poingstudios/godot-admob-plugin
##   2. Sätt use_mock = false i inspector / här
##   3. Byt PROD_* ID:n till dina riktiga Ad Unit IDs (se docs/ADMOB.md)
##   4. Använd use_test_ids = true under utveckling, false i production-build
##
## Remove Ads: om SaveManager.ads_removed är true skippas all annonsvisning.

signal initialized
signal interstitial_loaded
signal interstitial_failed(error: String)
signal interstitial_shown
signal interstitial_closed
signal rewarded_loaded
signal rewarded_failed(error: String)
signal rewarded_shown
signal rewarded_earned(reward_type: String, amount: int)
signal rewarded_closed
signal reward_cancelled(reward_type: String)
signal ads_availability_changed(ads_removed: bool)

# ---------------------------------------------------------------------------
# Google officiella TEST Ad Unit IDs (säkra för utveckling)
# https://developers.google.com/admob/android/test-ads
# ---------------------------------------------------------------------------
const TEST_APP_ID := "ca-app-pub-3940256099942544~3347511713"
const TEST_BANNER_ID := "ca-app-pub-3940256099942544/6300978111"
const TEST_INTERSTITIAL_ID := "ca-app-pub-3940256099942544/1033173712"
const TEST_REWARDED_ID := "ca-app-pub-3940256099942544/5224354917"

# ===========================================================================
# ★ RELEASE — Byt ut dessa till dina riktiga IDs från AdMob-konsolen ★
# ===========================================================================
# 1. Skapa app i https://apps.admob.com
# 2. Skapa Ad units: Interstitial + Rewarded
# 3. Klistra in ID:n här (eller via export-variabler i projekt-inställningar)
# 4. Sätt use_test_ids = false i production export
const PROD_APP_ID := "ca-app-pub-XXXXXXXXXXXXXXXX~YYYYYYYYYY"
const PROD_INTERSTITIAL_ID := "ca-app-pub-XXXXXXXXXXXXXXXX/INTERSTITIAL"
const PROD_REWARDED_ID := "ca-app-pub-XXXXXXXXXXXXXXXX/REWARDED"
# ===========================================================================

## true = Google test-ID:n (alltid under dev). false = PROD_* ovan.
@export var use_test_ids: bool = true
## true = simulera annonser (default, ingen plugin krävs).
@export var use_mock: bool = true
## Mock: hur länge "annonsen" visas (sekunder).
@export var mock_interstitial_seconds: float = 0.7
@export var mock_rewarded_seconds: float = 1.2
## Extra seconds added per prior extra-life video this run/session.
@export var mock_rewarded_extra_life_step: float = 1.85
@export var mock_rewarded_extra_life_cap: float = 12.0
## Visa interstitial efter var N:te död (1 = varje död).
@export var interstitial_every_n_deaths: int = 1
## Om true: logga mer i Output.
@export var debug_log: bool = true

enum RewardKind {
	EXTRA_LIFE,
	DOUBLE_COINS,
}

const REWARD_EXTRA_LIFE := "extra_life"
const REWARD_DOUBLE_COINS := "double_coins"

var _initialized: bool = false
var _interstitial_ready: bool = false
var _rewarded_ready: bool = false
var _showing: bool = false
var _death_count_session: int = 0
var _pending_reward_type: String = ""
var _pending_interstitial_cb: Callable = Callable()
var _pending_reward_success_cb: Callable = Callable()
var _pending_reward_fail_cb: Callable = Callable()

## Valfri native-plugin-nod (sätts när Poing/AdMob finns).
var _native: Object = null


func _ready() -> void:
	initialize()
	if OS.is_debug_build() and "--selftest-release-ui" in OS.get_cmdline_user_args():
		_selftest_release_ui.call_deferred()


# ===========================================================================
# Init / config
# ===========================================================================

func initialize() -> void:
	if _initialized:
		return
	_log("init — mock=%s test_ids=%s app=%s" % [
		str(use_mock), str(use_test_ids), get_app_id()
	])
	_try_bind_native_plugin()
	if use_mock or _native == null:
		use_mock = true
		_interstitial_ready = true
		_rewarded_ready = true
		_log("MOCK-läge aktivt (ingen native AdMob-plugin bunden)")
	else:
		_native_load_interstitial()
		_native_load_rewarded()
	_initialized = true
	initialized.emit()


func get_app_id() -> String:
	return TEST_APP_ID if use_test_ids else PROD_APP_ID


func get_interstitial_unit_id() -> String:
	return TEST_INTERSTITIAL_ID if use_test_ids else PROD_INTERSTITIAL_ID


func get_rewarded_unit_id() -> String:
	return TEST_REWARDED_ID if use_test_ids else PROD_REWARDED_ID


## true om spelaren köpt Remove Ads (eller debug-flagga).
func are_ads_removed() -> bool:
	var sm := get_node_or_null("/root/SaveManager")
	if sm and sm.has_method("is_ads_removed"):
		return bool(sm.is_ads_removed())
	if sm and "ads_removed" in sm:
		return bool(sm.ads_removed)
	return false


## Framtida IAP-hook: anropas när Remove Ads köps/återställs.
func set_ads_removed(removed: bool) -> void:
	var sm := get_node_or_null("/root/SaveManager")
	if sm and sm.has_method("set_ads_removed"):
		sm.set_ads_removed(removed)
	_log("ads_removed = %s" % str(removed))
	ads_availability_changed.emit(removed)


## Release (or debug --force-release-ui): mock ads never show an ad-like delay/screen.
func is_release_ui() -> bool:
	return (not OS.is_debug_build() or "--force-release-ui" in OS.get_cmdline_user_args())


func is_mock() -> bool:
	return use_mock


func is_showing() -> bool:
	return _showing


func is_interstitial_ready() -> bool:
	return _interstitial_ready and not are_ads_removed()


func is_rewarded_ready() -> bool:
	return _rewarded_ready and not are_ads_removed()


# ===========================================================================
# Interstitial
# ===========================================================================

## Anropa vid död. Räknar dödsfall och avgör om interstitial ska visas.
func should_show_interstitial_on_death() -> bool:
	if use_mock and is_release_ui():
		return false
	if are_ads_removed():
		return false
	if _showing:
		return false
	_death_count_session += 1
	var n: int = maxi(interstitial_every_n_deaths, 1)
	return (_death_count_session % n) == 0


## Ladda om interstitial (anropas automatiskt efter visning).
func load_interstitial() -> void:
	if are_ads_removed():
		_interstitial_ready = false
		return
	if use_mock:
		_interstitial_ready = true
		interstitial_loaded.emit()
		return
	_native_load_interstitial()


## Visa interstitial. on_closed anropas alltid när annonsen stängs
## (eller omedelbart om ads removed / ej redo / fail).
func show_interstitial(on_closed: Callable = Callable()) -> void:
	if use_mock and is_release_ui():
		_call_cb(on_closed)
		return
	if are_ads_removed():
		_log("interstitial skippad (ads removed)")
		_call_cb(on_closed)
		return
	if _showing:
		_log("interstitial skippad (redan visar annons)")
		_call_cb(on_closed)
		return
	if not _interstitial_ready and not use_mock:
		_log("interstitial ej redo — skippar")
		load_interstitial()
		_call_cb(on_closed)
		return

	_pending_interstitial_cb = on_closed
	_showing = true
	_analytics("ad_interstitial_show", {
		"unit_id": get_interstitial_unit_id(),
		"mock": use_mock,
	})
	interstitial_shown.emit()

	if use_mock:
		_mock_show_interstitial()
	else:
		_native_show_interstitial()


func _mock_show_interstitial() -> void:
	_log("MOCK interstitial (%ss)…" % str(mock_interstitial_seconds))
	await get_tree().create_timer(mock_interstitial_seconds).timeout
	_on_interstitial_closed()


func _on_interstitial_closed() -> void:
	_showing = false
	_interstitial_ready = false
	_log("interstitial closed")
	interstitial_closed.emit()
	_analytics("ad_interstitial_closed", {"mock": use_mock})
	var cb := _pending_interstitial_cb
	_pending_interstitial_cb = Callable()
	_call_cb(cb)
	# Preload next
	load_interstitial()


# ===========================================================================
# Rewarded
# ===========================================================================

func load_rewarded() -> void:
	if are_ads_removed():
		_rewarded_ready = false
		return
	if use_mock:
		_rewarded_ready = true
		rewarded_loaded.emit()
		return
	_native_load_rewarded()


## Visa rewarded. reward_type: "extra_life" | "double_coins"
## on_earned(reward_type, amount) vid lyckad belöning.
## on_closed() alltid när annonsen stängs (även om ej earned).
func show_rewarded(
	reward_type: String,
	on_earned: Callable = Callable(),
	on_closed: Callable = Callable()
) -> void:
	if are_ads_removed():
		_log("rewarded skippad (ads removed)")
		_call_cb(on_closed)
		return
	if _showing:
		_log("rewarded skippad (redan visar annons)")
		_call_cb(on_closed)
		return
	if not _rewarded_ready and not use_mock:
		_log("rewarded ej redo")
		load_rewarded()
		rewarded_failed.emit("not_ready")
		_call_cb(on_closed)
		return

	_pending_reward_type = reward_type
	_pending_reward_success_cb = on_earned
	_pending_reward_fail_cb = on_closed
	_showing = true
	_analytics("ad_rewarded_show", {
		"reward_type": reward_type,
		"unit_id": get_rewarded_unit_id(),
		"mock": use_mock,
	})
	rewarded_shown.emit()

	if use_mock:
		_mock_show_rewarded(reward_type)
	else:
		_native_show_rewarded(reward_type)


func _mock_show_rewarded(reward_type: String) -> void:
	var wait_s: float = mock_rewarded_seconds
	if reward_type == REWARD_EXTRA_LIFE:
		wait_s = minf(
			mock_rewarded_seconds + float(_pending_extra_life_uses) * mock_rewarded_extra_life_step,
			mock_rewarded_extra_life_cap
		)
	_log("MOCK rewarded '%s' (%ss, prior_uses=%d)…" % [reward_type, str(wait_s), _pending_extra_life_uses])
	if is_release_ui():
		await get_tree().process_frame
	else:
		await get_tree().create_timer(wait_s).timeout
	# Mock: alltid ge belöning (som att användaren tittade klart)
	_grant_reward(reward_type, 1)
	_on_rewarded_closed()
	_pending_extra_life_uses = 0


func _grant_reward(reward_type: String, amount: int) -> void:
	_log("reward earned: %s x%d" % [reward_type, amount])
	rewarded_earned.emit(reward_type, amount)
	_analytics("ad_rewarded_earned", {
		"reward_type": reward_type,
		"amount": amount,
		"mock": use_mock,
	})
	var cb := _pending_reward_success_cb
	_pending_reward_success_cb = Callable()
	if cb.is_valid():
		cb.call(reward_type, amount)


func _on_rewarded_closed() -> void:
	_showing = false
	_rewarded_ready = false
	var rtype := _pending_reward_type
	_pending_reward_type = ""
	_log("rewarded closed (%s)" % rtype)
	rewarded_closed.emit()
	_analytics("ad_rewarded_closed", {"reward_type": rtype, "mock": use_mock})
	var cb := _pending_reward_fail_cb
	_pending_reward_fail_cb = Callable()
	_pending_reward_success_cb = Callable()
	_call_cb(cb)
	load_rewarded()


## Convenience: extra liv. prior_uses = hur många video-continues redan i denna run
## (mock-ad blir längre ju fler gånger man använt den).
func show_rewarded_extra_life(
	on_earned: Callable = Callable(),
	on_closed: Callable = Callable(),
	prior_uses: int = 0
) -> void:
	_pending_extra_life_uses = maxi(prior_uses, 0)
	show_rewarded(REWARD_EXTRA_LIFE, on_earned, on_closed)


var _pending_extra_life_uses: int = 0


## Convenience: dubbla run-mynt
func show_rewarded_double_coins(on_earned: Callable = Callable(), on_closed: Callable = Callable()) -> void:
	show_rewarded(REWARD_DOUBLE_COINS, on_earned, on_closed)


# ===========================================================================
# Native plugin hooks (Poing Studios / godot-admob)
# ===========================================================================
#
# När plugin är installerat:
#   1. Sätt use_mock = false
#   2. Fyll i _try_bind_native_plugin() så _native pekar på plugin-API
#   3. Implementera _native_load_* / _native_show_* enligt plugin-docs
#
# Exempel (Poing, ungefärlig API — kontrollera aktuell version):
#   MobileAds.initialize()
#   var ad = InterstitialAd.new()
#   ad.load(unit_id, ...)
#   ad.show()
#

func _try_bind_native_plugin() -> void:
	# Placeholder: försök hitta vanliga autoload/plugin-namn.
	# Om inget finns → mock-läge.
	for path in [
		"/root/MobileAds",
		"/root/AdMob",
		"/root/PoingAdMob",
	]:
		var n := get_node_or_null(path)
		if n:
			_native = n
			_log("native plugin bunden: %s" % path)
			return
	# ClassDB (om plugin registrerar global klass)
	if ClassDB.class_exists("MobileAds"):
		_log("MobileAds-klass finns men ingen autoload — behåll mock tills integrerad")
	_native = null


func _native_load_interstitial() -> void:
	if _native == null:
		_interstitial_ready = false
		interstitial_failed.emit("no_plugin")
		return
	# TODO: anropa plugin load med get_interstitial_unit_id()
	# Vid success: _interstitial_ready = true; interstitial_loaded.emit()
	_interstitial_ready = false
	Log.w("[AdManager] native interstitial load ej implementerad — använd mock eller fyll i plugin-API")
	interstitial_failed.emit("not_implemented")


func _native_show_interstitial() -> void:
	if _native == null:
		_on_interstitial_closed()
		return
	# TODO: plugin show; på closed → _on_interstitial_closed()
	Log.w("[AdManager] native interstitial show ej implementerad")
	_on_interstitial_closed()


func _native_load_rewarded() -> void:
	if _native == null:
		_rewarded_ready = false
		rewarded_failed.emit("no_plugin")
		return
	# TODO: anropa plugin load med get_rewarded_unit_id()
	_rewarded_ready = false
	Log.w("[AdManager] native rewarded load ej implementerad — använd mock eller fyll i plugin-API")
	rewarded_failed.emit("not_implemented")


func _native_show_rewarded(_reward_type: String) -> void:
	if _native == null:
		_on_rewarded_closed()
		return
	# TODO: plugin show; på user earned reward → _grant_reward(...); closed → _on_rewarded_closed()
	Log.w("[AdManager] native rewarded show ej implementerad")
	_on_rewarded_closed()


# ===========================================================================
# Helpers
# ===========================================================================

func _call_cb(cb: Callable) -> void:
	if cb.is_valid():
		cb.call()


func _analytics(event_name: String, payload: Dictionary = {}) -> void:
	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("log_event"):
		an.log_event(event_name, payload)


func _log(msg: String) -> void:
	if debug_log:
		Log.p("[AdManager] ", msg)


## Debug / Options: tvinga Remove Ads av/på utan IAP (sparar till SaveManager).
func debug_toggle_ads_removed() -> void:
	set_ads_removed(not are_ads_removed())


## Info-dict för UI / debug HUD.
func get_status() -> Dictionary:
	return {
		"mock": use_mock,
		"test_ids": use_test_ids,
		"ads_removed": are_ads_removed(),
		"interstitial_ready": _interstitial_ready,
		"rewarded_ready": _rewarded_ready,
		"showing": _showing,
		"deaths_session": _death_count_session,
		"interstitial_id": get_interstitial_unit_id(),
		"rewarded_id": get_rewarded_unit_id(),
	}


## Debug-only check (--selftest-release-ui): ad timings + menu/options visibility + no MOCK text.
func _selftest_release_ui() -> void:
	await get_tree().create_timer(3.0).timeout
	var shown := [false]
	var on_shown := func() -> void: shown[0] = true
	interstitial_shown.connect(on_shown)
	var r := {"release_ui": is_release_ui()}
	for kind in ["life", "coins", "inter"]:
		var done := [false, false]
		var t0 := Time.get_ticks_msec()
		var earned := func(_t: String, _a: int) -> void: done[1] = true
		var closed := func() -> void: done[0] = true
		match kind:
			"life": show_rewarded_extra_life(earned, closed, 0)
			"coins": show_rewarded_double_coins(earned, closed)
			"inter": show_interstitial(closed)
		while not done[0]:
			await get_tree().process_frame
		r[kind + "_ms"] = Time.get_ticks_msec() - t0
		r[kind + "_earned"] = done[1]
	r["inter_shown"] = shown[0]
	r["interstitial_on_death"] = should_show_interstitial_on_death()
	interstitial_shown.disconnect(on_shown)
	var opt: Node = load("res://scenes/menus/Options.tscn").instantiate()
	get_tree().root.add_child(opt)
	await get_tree().process_frame
	var sb := opt.get_node_or_null("Center/Panel/Scroll/VBox/ShopButton") as CanvasItem
	var rb := opt.get_node_or_null("Center/Panel/Scroll/VBox/RestoreButton") as CanvasItem
	r["options_shop_visible"] = sb != null and sb.visible
	r["options_restore_visible"] = rb != null and rb.visible
	opt.queue_free()
	var cs := get_tree().current_scene
	var shop := cs.get_node_or_null("%ShopButton") if cs else null
	if shop == null and cs:
		shop = cs.find_child("ShopButton", true, false)
	r["menu_shop_visible"] = shop != null and (shop as CanvasItem).is_visible_in_tree()
	var mock_hits := []
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if (n is Label or n is Button) and (n as CanvasItem).is_visible_in_tree() and "MOCK" in str(n.text).to_upper():
			mock_hits.append(str(n.get_path()))
	r["visible_mock_text"] = mock_hits
	print("SELFTEST_RELEASE_UI ", JSON.stringify(r))
