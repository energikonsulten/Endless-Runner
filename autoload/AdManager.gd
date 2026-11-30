extends Node
## Autoload: AdMob rewarded (+ interstitial, off in phase A) via poingstudios godot-admob-plugin v5.1.0.
##
## use_mock = kill-switch, default TRUE in the repo: a normal build makes no ad network calls.
## Only a DEBUG build may switch to real (test) ads: with --qa, or with the ProjectSettings
## override cyber_runner/ads/debug_real_ads=true (never set in the committed project.godot).
## The real plugin path only runs on Android when the native plugin singleton exists.
## Desktop/editor always uses the mock (QA unchanged).
## Unit IDs: Google's public TEST IDs only in debug builds or with --qa. Real IDs are never
## in the repo; a release export may inject them via ProjectSettings (SETTING_* below).
## Missing -> ads fall back to mock (fail-safe, game runs as in 0.2.17).
##
## Remove Ads: if SaveManager.ads_removed is true, every ad is skipped.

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
## Plan section 1 API (0.3.0)
signal rewarded_finished(placement: StringName, granted: bool)
signal interstitial_finished(shown: bool)
signal fullscreen_started(format: StringName)   # real ads only: Game3D pauses + mutes
signal fullscreen_finished(format: StringName)  # real ads only: restore
signal ads_ready_changed()

# Google's official TEST ad unit IDs (safe for development)
# https://developers.google.com/admob/android/test-ads
const TEST_APP_ID := "ca-app-pub-3940256099942544~3347511713"
const TEST_INTERSTITIAL_ID := "ca-app-pub-3940256099942544/1033173712"
const TEST_REWARDED_ID := "ca-app-pub-3940256099942544/5224354917"

## Release-only unit IDs: injected at release export (gitignored config on the build PC),
## never committed. Empty -> no real ads (mock fallback).
const SETTING_REWARDED_ID := "cyber_runner/ads/android_rewarded_unit_id"
const SETTING_INTERSTITIAL_ID := "cyber_runner/ads/android_interstitial_unit_id"
const SETTING_APP_ID := "admob/general/android/app_id"
## Debug-only override for QA builds (e.g. emulator APK). Ignored in release builds.
const SETTING_DEBUG_REAL_ADS := "cyber_runner/ads/debug_real_ads"

## true = simulera annonser (default, ingen plugin krävs).
@export var use_mock: bool = true
## Phase A: rewarded only. true = interstitial is never shown (K4).
@export var rewarded_only: bool = true
## BLOCKED (plan section 4, Privacy gate): ad_revenue stays on-device only. No AnalyticsManager
## call for ad_revenue exists in this build; the flag stays false until Privacy approves.
@export var ads_revenue_offdevice_enabled: bool = false
## Mock: hur länge "annonsen" visas (sekunder).
@export var mock_interstitial_seconds: float = 0.7
@export var mock_rewarded_seconds: float = 1.2
## Extra seconds added per prior extra-life video this run/session.
@export var mock_rewarded_extra_life_step: float = 1.85
@export var mock_rewarded_extra_life_cap: float = 12.0
## Om true: logga mer i Output.
@export var debug_log: bool = true

enum RewardKind {
	EXTRA_LIFE,
	DOUBLE_COINS,
}

const REWARD_EXTRA_LIFE := "extra_life"
const REWARD_DOUBLE_COINS := "double_coins"

const PLACEMENT_CONTINUE := &"continue"
const PLACEMENT_DOUBLE := &"double_coins"
## Interstitial (plan section 1): runs_since_interstitial >= 3 AND >= 180 s since last
## fullscreen AND never on the first run ever.
const IV_EVERY_N_RUNS := 3
const IV_MIN_GAP_S := 180
const STATE_PATH := "user://ads_state.cfg"
const LOAD_RETRY_MAX := 5
const REVENUE_LOG_PATH := "user://ads_revenue.log"

var _initialized: bool = false
var _interstitial_ready: bool = false
var _rewarded_ready: bool = false
var _showing: bool = false
var _pending_reward_type: String = ""
var _pending_interstitial_cb: Callable = Callable()
var _pending_reward_success_cb: Callable = Callable()
var _pending_reward_fail_cb: Callable = Callable()

var _pending_granted: bool = false

## Real plugin path (Android + native singleton + unit IDs). false = mock.
var _real: bool = false
## "off" | "consent" | "init" | "ready" | "blocked"
var _ads_state: String = "off"
var _rewarded_ad: RewardedAd = null
var _interstitial_ad: InterstitialAd = null
var _rewarded_loading: bool = false
var _interstitial_loading: bool = false
var _rewarded_retry: int = 0
var _interstitial_retry: int = 0
var _real_earned: bool = false
var _fullscreen_active: bool = false

## Persisted in user://ads_state.cfg (AdManager owns it, no SaveManager schema change).
var _total_runs_ever: int = 0
var _runs_since_interstitial: int = 0
var _last_fullscreen_unix: int = 0
var _double_claimed_run_key: String = ""
## Per-session run identity (K3: on_run_finished exactly once per run).
var _session_tag: String = ""
var _run_seq: int = 0
var _last_finished_run_id: int = 0


func _ready() -> void:
	initialize()
	if OS.is_debug_build() and "--selftest-release-ui" in OS.get_cmdline_user_args():
		_selftest_release_ui.call_deferred()
	if OS.is_debug_build() and "--selftest-ads" in OS.get_cmdline_user_args():
		_selftest_ads.call_deferred()


# ===========================================================================
# Init / config
# ===========================================================================

func initialize() -> void:
	if _initialized:
		return
	# Ad callbacks must run even while the tree is paused for a fullscreen ad.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_state()
	_session_tag = str(_now())
	if use_mock and _debug_real_ads_requested():
		use_mock = false
	_log("init — mock=%s test_ids=%s app=%s rewarded_only=%s" % [
		str(use_mock), str(uses_test_ids()), get_app_id(), str(rewarded_only)
	])
	if not use_mock and _can_use_real_plugin():
		_real = true
		_log("REAL mode (poing plugin): UMP consent → MobileAds.initialize → preload")
		_start_consent_flow()
	else:
		use_mock = true
		_interstitial_ready = true
		_rewarded_ready = true
		_log("MOCK-läge aktivt (ingen native AdMob-plugin bunden)")
	_initialized = true
	initialized.emit()


## Debug QA only: --qa or the cyber_runner/ads/debug_real_ads override. Never in release.
func _debug_real_ads_requested() -> bool:
	if not OS.is_debug_build():
		return false
	return "--qa" in OS.get_cmdline_user_args() or bool(ProjectSettings.get_setting(SETTING_DEBUG_REAL_ADS, false))


## Real ads only on Android with the native plugin and a rewarded unit id.
## Desktop/editor -> mock (QA unchanged). Release without injected IDs -> mock (fail-safe).
func _can_use_real_plugin() -> bool:
	if not Engine.has_singleton("PoingGodotAdMob"):
		return false
	if get_rewarded_unit_id().is_empty():
		_log("no rewarded unit id in this build → mock")
		return false
	return true


## Test IDs only in debug builds or with --qa (never in a plain release build).
func uses_test_ids() -> bool:
	return OS.is_debug_build() or "--qa" in OS.get_cmdline_user_args()


func get_app_id() -> String:
	return str(ProjectSettings.get_setting(SETTING_APP_ID, TEST_APP_ID))


func get_interstitial_unit_id() -> String:
	if uses_test_ids():
		return TEST_INTERSTITIAL_ID
	return str(ProjectSettings.get_setting(SETTING_INTERSTITIAL_ID, ""))


func get_rewarded_unit_id() -> String:
	if uses_test_ids():
		return TEST_REWARDED_ID
	return str(ProjectSettings.get_setting(SETTING_REWARDED_ID, ""))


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


## placement = &"" keeps the old meaning; with a placement also checks Casual-only
## (K5) and double_coins 1x/run.
func is_rewarded_ready(placement: StringName = &"") -> bool:
	if are_ads_removed():
		return false
	if placement != &"" and not _placement_allowed(placement):
		return false
	return _rewarded_ready


## consent OK + SDK initialised + not mock.
func is_ads_ready() -> bool:
	return _real and _ads_state == "ready"


func is_double_claimed_this_run() -> bool:
	return _double_claimed_run_key != "" and _double_claimed_run_key == current_run_key()


func _placement_allowed(placement: StringName) -> bool:
	# Rewarded only exists in Casual (K5, defence in depth; UI hides it too).
	if _is_hardcore():
		return false
	if placement == PLACEMENT_DOUBLE and is_double_claimed_this_run():
		return false
	return true


func _placement_for(reward_type: String) -> StringName:
	return PLACEMENT_DOUBLE if reward_type == REWARD_DOUBLE_COINS else PLACEMENT_CONTINUE


func _is_hardcore() -> bool:
	var gm := get_node_or_null("/root/GameMode")
	return gm != null and gm.has_method("is_hardcore") and bool(gm.is_hardcore())


# ===========================================================================
# Runs (plan section 1, K3)
# ===========================================================================

## Game3D calls this at every fresh run start (not on revive). Returns the run id.
func on_run_started() -> int:
	_run_seq += 1
	return _run_seq


func current_run_key() -> String:
	return "%s:%d" % [_session_tag, _run_seq]


## Exactly once per run (guarded by run id): a revive + second death does not count again.
func on_run_finished(run_id: int) -> void:
	if run_id <= 0 or run_id == _last_finished_run_id:
		return
	_last_finished_run_id = run_id
	_total_runs_ever += 1
	_runs_since_interstitial += 1
	_save_state()
	_log("run finished id=%d total=%d since_iv=%d" % [run_id, _total_runs_ever, _runs_since_interstitial])


## K1: a revive restarts the 180 s interstitial timer.
func note_revive() -> void:
	_last_fullscreen_unix = _now()
	_save_state()


# ===========================================================================
# Interstitial
# ===========================================================================

## Pure check, no side effects (K1). Kept for older callers / selftests.
func should_show_interstitial_on_death() -> bool:
	return can_show_interstitial()


static func interstitial_rules_ok(runs_since: int, total_runs: int, last_fullscreen_unix: int, now_unix: int) -> bool:
	return runs_since >= IV_EVERY_N_RUNS and (now_unix - last_fullscreen_unix) >= IV_MIN_GAP_S and total_runs > 1


func can_show_interstitial() -> bool:
	if rewarded_only:
		return false
	if use_mock and is_release_ui():
		return false
	if are_ads_removed() or _showing:
		return false
	if _real and not _interstitial_ready:
		return false
	return interstitial_rules_ok(_runs_since_interstitial, _total_runs_ever, _last_fullscreen_unix, _now())


## Retry/menu: true = an interstitial is shown, wait for interstitial_finished.
## false = carry on at once (never blocks a scene change).
func maybe_show_interstitial() -> bool:
	if not can_show_interstitial():
		return false
	show_interstitial(func() -> void: interstitial_finished.emit.call_deferred(true))
	return true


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
		_on_fullscreen_showed(&"interstitial", false)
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
	_on_fullscreen_finished(&"interstitial")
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
	var placement := _placement_for(reward_type)
	if not _placement_allowed(placement):
		_log("rewarded '%s' blocked (hardcore or already claimed this run)" % reward_type)
		rewarded_finished.emit(placement, false)
		_call_cb(on_closed)
		return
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
	_pending_granted = false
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
	_pending_granted = true
	if _placement_for(reward_type) == PLACEMENT_DOUBLE:
		_double_claimed_run_key = current_run_key()
	else:
		_last_fullscreen_unix = _now()  # K1: revive restarts the 180 s timer
	_save_state()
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
	rewarded_finished.emit(_placement_for(rtype), _pending_granted)
	_pending_granted = false
	_analytics("ad_rewarded_closed", {"reward_type": rtype, "mock": use_mock})
	var cb := _pending_reward_fail_cb
	_pending_reward_fail_cb = Callable()
	_pending_reward_success_cb = Callable()
	_call_cb(cb)
	load_rewarded()
	ads_ready_changed.emit()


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
# Real plugin path (poingstudios godot-admob-plugin v5.1.0), plan section 3
# ===========================================================================

func _start_consent_flow() -> void:
	_ads_state = "consent"
	var params := ConsentRequestParameters.new()
	if uses_test_ids() and "--ump-eea" in OS.get_cmdline_user_args():
		var dbg := ConsentDebugSettings.new()
		dbg.debug_geography = DebugGeography.Values.EEA
		params.consent_debug_settings = dbg
	# Every start: refresh consent info (the TC string can expire).
	UserMessagingPlatform.consent_information.update(
		params, _on_consent_info_updated, _on_consent_info_failed
	)


func _on_consent_info_updated() -> void:
	var ci := UserMessagingPlatform.consent_information
	if ci.get_is_consent_form_available() and ci.get_consent_status() == ConsentInformation.ConsentStatus.REQUIRED:
		UserMessagingPlatform.load_consent_form(_on_consent_form_loaded, _on_consent_form_failed)
	else:
		_after_consent()


func _on_consent_info_failed(form_error: FormError) -> void:
	_log("UMP update failed: %s" % (form_error.message if form_error else "?"))
	_after_consent()  # falls back to the stored consent status


func _on_consent_form_loaded(form: ConsentForm) -> void:
	form.show(func(_e: FormError) -> void: _after_consent())


func _on_consent_form_failed(form_error: FormError) -> void:
	_log("UMP form load failed: %s" % (form_error.message if form_error else "?"))
	_after_consent()


## No ad request before consent is OBTAINED (also when declined -> non-personalised) or NOT_REQUIRED.
func _after_consent() -> void:
	var st := UserMessagingPlatform.consent_information.get_consent_status()
	_log("UMP consent status=%d" % st)
	if st == ConsentInformation.ConsentStatus.OBTAINED or st == ConsentInformation.ConsentStatus.NOT_REQUIRED:
		if _ads_state == "consent" or _ads_state == "blocked":
			_init_sdk()
	else:
		_ads_state = "blocked"
		_rewarded_ready = false
		_interstitial_ready = false
		ads_ready_changed.emit()


func _init_sdk() -> void:
	_ads_state = "init"
	var listener := OnInitializationCompleteListener.new()
	listener.on_initialization_complete = func(_status: InitializationStatus) -> void: _on_sdk_ready()
	MobileAds.initialize(listener)


func _on_sdk_ready() -> void:
	_ads_state = "ready"
	_log("MobileAds initialized → preload")
	_native_load_rewarded()
	if not rewarded_only:
		_native_load_interstitial()
	ads_ready_changed.emit()


func is_privacy_options_required() -> bool:
	if not _real:
		return false
	return (
		UserMessagingPlatform.consent_information.get_privacy_options_requirement_status()
		== ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED
	)


func show_privacy_options() -> void:
	if not _real:
		return
	UserMessagingPlatform.show_privacy_options_form(func(_e: FormError) -> void: _after_consent())


## Debug/--qa only: forget consent so the form shows again on next start.
func reset_consent_for_qa() -> void:
	if _real and uses_test_ids():
		UserMessagingPlatform.consent_information.reset()
		_log("UMP consent reset (QA)")


func _err_text(e: Object) -> String:
	if e != null and "message" in e:
		return str(e.message)
	return "unknown"


func _schedule_retry(rewarded: bool) -> void:
	var n: int = (_rewarded_retry if rewarded else _interstitial_retry) + 1
	if rewarded:
		_rewarded_retry = n
	else:
		_interstitial_retry = n
	if n > LOAD_RETRY_MAX:
		return
	var t := get_tree().create_timer(15.0 * n, true)
	t.timeout.connect(_native_load_rewarded if rewarded else _native_load_interstitial)


func _on_fullscreen_showed(format: StringName, real_ad: bool) -> void:
	# Both formats count toward the 180 s gap.
	_last_fullscreen_unix = _now()
	if format == &"interstitial":
		_runs_since_interstitial = 0
	_save_state()
	if real_ad and not _fullscreen_active:
		_fullscreen_active = true
		fullscreen_started.emit(format)


func _on_fullscreen_finished(format: StringName) -> void:
	if _fullscreen_active:
		_fullscreen_active = false
		fullscreen_finished.emit(format)


func _native_load_interstitial() -> void:
	if not _real or _ads_state != "ready" or rewarded_only or are_ads_removed():
		_interstitial_ready = false
		return
	if _interstitial_loading or (_interstitial_ready and _interstitial_ad != null):
		return
	_interstitial_loading = true
	if _interstitial_ad != null:
		_interstitial_ad.destroy()
		_interstitial_ad = null
	var cb := InterstitialAdLoadCallback.new()
	cb.on_ad_loaded = _on_real_interstitial_loaded
	cb.on_ad_failed_to_load = func(e: LoadAdError) -> void:
		_interstitial_loading = false
		_interstitial_ready = false
		interstitial_failed.emit(_err_text(e))
		_schedule_retry(false)
	InterstitialAdLoader.new().load(get_interstitial_unit_id(), AdRequest.new(), cb)


func _on_real_interstitial_loaded(ad: InterstitialAd) -> void:
	_interstitial_loading = false
	_interstitial_retry = 0
	_interstitial_ad = ad
	ad.full_screen_content_callback.on_ad_showed_full_screen_content = func() -> void:
		_on_fullscreen_showed(&"interstitial", true)
	ad.full_screen_content_callback.on_ad_dismissed_full_screen_content = func() -> void:
		_on_real_interstitial_done()
	ad.full_screen_content_callback.on_ad_failed_to_show_full_screen_content = func(_e: AdError) -> void:
		_on_real_interstitial_done()
	ad.on_ad_paid = func(v: AdValue) -> void:
		_on_ad_paid(&"interstitial", &"interstitial", get_interstitial_unit_id(), v)
	_interstitial_ready = true
	interstitial_loaded.emit()


func _native_show_interstitial() -> void:
	if _interstitial_ad == null:
		_on_interstitial_closed()
		return
	_interstitial_ad.show()


func _on_real_interstitial_done() -> void:
	if _interstitial_ad != null:
		_interstitial_ad.destroy()
		_interstitial_ad = null
	_on_interstitial_closed()  # -> load_interstitial() preloads the next one


func _native_load_rewarded() -> void:
	if not _real or _ads_state != "ready" or are_ads_removed():
		_rewarded_ready = false
		return
	if _rewarded_loading or (_rewarded_ready and _rewarded_ad != null):
		return
	_rewarded_loading = true
	if _rewarded_ad != null:
		_rewarded_ad.destroy()
		_rewarded_ad = null
	var cb := RewardedAdLoadCallback.new()
	cb.on_ad_loaded = _on_real_rewarded_loaded
	cb.on_ad_failed_to_load = func(e: LoadAdError) -> void:
		_rewarded_loading = false
		_rewarded_ready = false
		rewarded_failed.emit(_err_text(e))
		ads_ready_changed.emit()
		_schedule_retry(true)
	RewardedAdLoader.new().load(get_rewarded_unit_id(), AdRequest.new(), cb)


func _on_real_rewarded_loaded(ad: RewardedAd) -> void:
	_rewarded_loading = false
	_rewarded_retry = 0
	_rewarded_ad = ad
	ad.full_screen_content_callback.on_ad_showed_full_screen_content = func() -> void:
		_on_fullscreen_showed(&"rewarded", true)
	ad.full_screen_content_callback.on_ad_dismissed_full_screen_content = func() -> void:
		_on_real_rewarded_done()
	ad.full_screen_content_callback.on_ad_failed_to_show_full_screen_content = func(_e: AdError) -> void:
		_on_real_rewarded_done()
	ad.on_ad_paid = func(v: AdValue) -> void:
		_on_ad_paid(&"rewarded", _placement_for(_pending_reward_type), get_rewarded_unit_id(), v)
	_rewarded_ready = true
	rewarded_loaded.emit()
	ads_ready_changed.emit()


func _native_show_rewarded(_reward_type: String) -> void:
	if _rewarded_ad == null:
		_on_rewarded_closed()
		return
	_real_earned = false
	var listener := OnUserEarnedRewardListener.new()
	listener.on_user_earned_reward = func(_item: RewardedItem) -> void: _real_earned = true
	_rewarded_ad.show(listener)


## Reward only on on_user_earned_reward; dismissed/failed without it -> no reward.
func _on_real_rewarded_done() -> void:
	# The earned callback is deferred too: give it two frames to land.
	await get_tree().process_frame
	await get_tree().process_frame
	if _real_earned:
		_grant_reward(_pending_reward_type, 1)
	_real_earned = false
	if _rewarded_ad != null:
		_rewarded_ad.destroy()
		_rewarded_ad = null
	_on_fullscreen_finished(&"rewarded")
	_on_rewarded_closed()  # -> load_rewarded() preloads the next one


## Paid event -> ONLY a local JSONL line in user://ads_revenue.log (plan section 4).
## No device id, no AnalyticsManager, no Firebase.
func _on_ad_paid(format: StringName, placement: StringName, ad_unit: String, v: AdValue) -> void:
	if v == null:
		return
	var precision_names := ["UNKNOWN", "ESTIMATED", "PUBLISHER_PROVIDED", "PRECISE"]
	var line := {
		"t": _now(),
		"format": str(format),
		"placement": str(placement),
		"value_micros": v.value_micros,
		"currency": v.currency_code,
		"precision": precision_names[v.precision] if v.precision >= 0 and v.precision < precision_names.size() else str(v.precision),
		"ad_unit": ad_unit,
	}
	var f := FileAccess.open(REVENUE_LOG_PATH, FileAccess.READ_WRITE if FileAccess.file_exists(REVENUE_LOG_PATH) else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(JSON.stringify(line))
	f.close()


# ===========================================================================
# Persistence (user://ads_state.cfg)
# ===========================================================================

func _now() -> int:
	return int(Time.get_unix_time_from_system())


func _load_state() -> void:
	var cf := ConfigFile.new()
	if cf.load(STATE_PATH) != OK:
		return
	_total_runs_ever = int(cf.get_value("ads", "total_runs_ever", 0))
	_runs_since_interstitial = int(cf.get_value("ads", "runs_since_interstitial", 0))
	_last_fullscreen_unix = int(cf.get_value("ads", "last_fullscreen_unix", 0))
	_double_claimed_run_key = str(cf.get_value("ads", "double_claimed_run_id", ""))


func _save_state() -> void:
	var cf := ConfigFile.new()
	cf.set_value("ads", "total_runs_ever", _total_runs_ever)
	cf.set_value("ads", "runs_since_interstitial", _runs_since_interstitial)
	cf.set_value("ads", "last_fullscreen_unix", _last_fullscreen_unix)
	cf.set_value("ads", "double_claimed_run_id", _double_claimed_run_key)
	cf.save(STATE_PATH)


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
		"test_ids": uses_test_ids(),
		"ads_removed": are_ads_removed(),
		"interstitial_ready": _interstitial_ready,
		"rewarded_ready": _rewarded_ready,
		"showing": _showing,
		"real": _real,
		"ads_state": _ads_state,
		"rewarded_only": rewarded_only,
		"total_runs_ever": _total_runs_ever,
		"runs_since_interstitial": _runs_since_interstitial,
		"last_fullscreen_unix": _last_fullscreen_unix,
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


## Debug-only (--selftest-ads): interstitial rules, K1/K3/K4/K5 guards. State is restored after.
func _selftest_ads() -> void:
	await get_tree().create_timer(2.0).timeout
	var snap := [_total_runs_ever, _runs_since_interstitial, _last_fullscreen_unix, _double_claimed_run_key, _run_seq, _last_finished_run_id, rewarded_only]
	var now := _now()
	var r := {}
	r["rule_run1"] = interstitial_rules_ok(1, 1, 0, now)
	r["rule_run2"] = interstitial_rules_ok(2, 2, 0, now)
	r["rule_run3_gap_ok"] = interstitial_rules_ok(3, 3, now - 181, now)
	r["rule_run3_gap_179"] = interstitial_rules_ok(3, 3, now - 179, now)
	r["rule_first_run_ever"] = interstitial_rules_ok(3, 1, 0, now)
	# K3: same run id twice -> counted once
	var id := on_run_started()
	var before := _total_runs_ever
	on_run_finished(id)
	on_run_finished(id)
	r["k3_counted_once"] = (_total_runs_ever - before) == 1
	# K4: rewarded_only blocks interstitial even when rules pass
	_runs_since_interstitial = 5
	_total_runs_ever = maxi(_total_runs_ever, 5)
	_last_fullscreen_unix = 0
	rewarded_only = true
	r["k4_rewarded_only_blocks_iv"] = not can_show_interstitial()
	# K1: revive restarts the 180 s timer
	rewarded_only = false
	var allowed_before := interstitial_rules_ok(_runs_since_interstitial, _total_runs_ever, _last_fullscreen_unix, _now())
	note_revive()
	r["k1_revive_restarts_timer"] = allowed_before and not interstitial_rules_ok(_runs_since_interstitial, _total_runs_ever, _last_fullscreen_unix, _now())
	# double_coins 1x/run
	_double_claimed_run_key = current_run_key()
	r["double_blocked_after_claim"] = not is_rewarded_ready(PLACEMENT_DOUBLE)
	_double_claimed_run_key = ""
	# K5: hardcore -> no rewarded placements
	var gm := get_node_or_null("/root/GameMode")
	if gm and gm.has_method("set_mode"):
		var prev: String = str(gm.current_mode)
		gm.set_mode("hardcore")
		r["k5_hardcore_continue_blocked"] = not is_rewarded_ready(PLACEMENT_CONTINUE)
		r["k5_hardcore_double_blocked"] = not is_rewarded_ready(PLACEMENT_DOUBLE)
		var fin := [null]
		var on_fin := func(p: StringName, g: bool) -> void: fin[0] = [p, g]
		rewarded_finished.connect(on_fin)
		show_rewarded(REWARD_EXTRA_LIFE)
		rewarded_finished.disconnect(on_fin)
		r["k5_show_continue_hardcore_granted_false"] = fin[0] != null and fin[0][1] == false
		gm.set_mode(prev)
		r["casual_continue_ready"] = is_rewarded_ready(PLACEMENT_CONTINUE)
	r["mode"] = "real" if _real else "mock"
	r["unit_rewarded"] = get_rewarded_unit_id()
	r["unit_interstitial"] = get_interstitial_unit_id()
	_total_runs_ever = snap[0]
	_runs_since_interstitial = snap[1]
	_last_fullscreen_unix = snap[2]
	_double_claimed_run_key = snap[3]
	_run_seq = snap[4]
	_last_finished_run_id = snap[5]
	rewarded_only = snap[6]
	_save_state()
	var ok := true
	for k in ["k3_counted_once", "k4_rewarded_only_blocks_iv", "k1_revive_restarts_timer", "double_blocked_after_claim", "rule_run3_gap_ok"]:
		ok = ok and bool(r.get(k, false))
	ok = ok and not r["rule_run1"] and not r["rule_run2"] and not r["rule_run3_gap_179"] and not r["rule_first_run_ever"]
	for k2 in ["k5_hardcore_continue_blocked", "k5_hardcore_double_blocked", "k5_show_continue_hardcore_granted_false", "casual_continue_ready"]:
		ok = ok and bool(r.get(k2, false))
	r["PASS"] = ok
	print("SELFTEST_ADS ", JSON.stringify(r))
