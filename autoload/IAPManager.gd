extends Node
## Autoload: Google Play Billing (IAP) — mock som default.
##
## Produkter (engångs / consumable):
##   remove_ads  — engångsköp, sätter SaveManager.ads_removed
##   coins_500   — consumable, +500 mynt till banken
##
## Inför release:
##   1. Skapa produkter i Google Play Console → Monetize → Products
##   2. Byt PROD_* product IDs nedan till exakta Play-ID:n
##   3. Installera GodotGooglePlayBilling (eller liknande) plugin
##   4. Sätt use_mock = false och fyll i _native_* hooks
##   5. Se docs/IAP.md

signal products_loaded(products: Array)
signal products_failed(error: String)
signal purchase_started(product_id: String)
signal purchase_succeeded(product_id: String, reward: Dictionary)
signal purchase_failed(product_id: String, error: String)
signal purchase_cancelled(product_id: String)
signal restore_finished(restored_ids: Array)

# ===========================================================================
# ★ RELEASE — Byt product IDs till exakta ID:n från Play Console ★
# ===========================================================================
# Play Console → Monetize with Play → Products → In-app products
# Product ID måste matcha 1:1 (case-sensitive).
const PRODUCT_REMOVE_ADS := "remove_ads"       # TODO: t.ex. "com.yourstudio.endlessrunner.remove_ads"
const PRODUCT_COINS_500 := "coins_500"         # TODO: t.ex. "com.yourstudio.endlessrunner.coins_500"
# ===========================================================================

## Lokala katalog-nycklar (stabila i kod oavsett Play-ID).
const ID_REMOVE_ADS := "remove_ads"
const ID_COINS_500 := "coins_500"

## Mock-priser (visas i UI tills native query_sku_details finns).
const MOCK_CATALOG: Dictionary = {
	ID_REMOVE_ADS: {
		"product_id": PRODUCT_REMOVE_ADS,
		"title": "Remove Ads",
		"description": "No interstitial ads. Rewarded ads may still be offered later if you want.",
		"price_label": "$2.99",
		"price_micros": 2990000,
		"currency": "USD",
		"type": "non_consumable",
		"reward": {"ads_removed": true},
	},
	ID_COINS_500: {
		"product_id": PRODUCT_COINS_500,
		"title": "Coin Pack",
		"description": "500 coins added to your bank.",
		"price_label": "$0.99",
		"price_micros": 990000,
		"currency": "USD",
		"type": "consumable",
		"reward": {"coins": 500},
	},
}

## true = simulera köp (default). false = native Play Billing (när implementerat).
@export var use_mock: bool = true
## Mock: delay innan "köp lyckades".
@export var mock_purchase_seconds: float = 0.8
@export var debug_log: bool = true

var _products: Dictionary = {} ## catalog_key -> product dict
var _ready_products: bool = false
var _purchasing: bool = false
var _native: Object = null


func _ready() -> void:
	load_products()


# ===========================================================================
# Katalog
# ===========================================================================

func load_products() -> void:
	if use_mock or not _try_bind_native():
		use_mock = true
		_products = {}
		for key in MOCK_CATALOG.keys():
			_products[key] = MOCK_CATALOG[key].duplicate(true)
		_ready_products = true
		_log("MOCK produkter laddade: %s" % str(_products.keys()))
		products_loaded.emit(get_products_list())
		return
	_native_query_products()


func is_catalog_ready() -> bool:
	return _ready_products


func get_products_list() -> Array:
	var out: Array = []
	for key in _products.keys():
		var p: Dictionary = _products[key].duplicate(true)
		p["id"] = key
		p["owned"] = is_owned(key)
		out.append(p)
	return out


func get_product(catalog_id: String) -> Dictionary:
	if _products.has(catalog_id):
		var p: Dictionary = _products[catalog_id].duplicate(true)
		p["id"] = catalog_id
		p["owned"] = is_owned(catalog_id)
		return p
	return {}


func get_price_label(catalog_id: String) -> String:
	var p := get_product(catalog_id)
	return str(p.get("price_label", "—"))


func is_owned(catalog_id: String) -> bool:
	# Non-consumable: Remove Ads speglas i SaveManager
	if catalog_id == ID_REMOVE_ADS:
		return _ads_already_removed()
	# Consumables ägs aldrig permanent
	return false


func can_purchase(catalog_id: String) -> bool:
	if not _ready_products:
		return false
	if _purchasing:
		return false
	if not _products.has(catalog_id):
		return false
	if is_owned(catalog_id):
		return false
	return true


func is_purchasing() -> bool:
	return _purchasing


# ===========================================================================
# Köp
# ===========================================================================

## Starta köp. catalog_id: "remove_ads" | "coins_500"
func purchase(catalog_id: String) -> void:
	if not can_purchase(catalog_id):
		var reason := "cannot_purchase"
		if is_owned(catalog_id):
			reason = "already_owned"
		elif _purchasing:
			reason = "busy"
		elif not _ready_products:
			reason = "catalog_not_ready"
		_log("purchase blockerad (%s): %s" % [catalog_id, reason])
		purchase_failed.emit(catalog_id, reason)
		return

	_purchasing = true
	purchase_started.emit(catalog_id)
	_analytics("iap_purchase_started", {"product_id": catalog_id, "mock": use_mock})
	_log("purchase start: %s" % catalog_id)

	if use_mock:
		_mock_purchase(catalog_id)
	else:
		_native_purchase(catalog_id)


func _mock_purchase(catalog_id: String) -> void:
	_log("MOCK purchase (%ss)…" % str(mock_purchase_seconds))
	await get_tree().create_timer(mock_purchase_seconds).timeout
	# Mock: alltid lyckas (som godkänd betalning)
	_complete_purchase(catalog_id)


func _complete_purchase(catalog_id: String) -> void:
	var reward := _grant_reward(catalog_id)
	_purchasing = false
	_log("purchase OK: %s reward=%s" % [catalog_id, str(reward)])
	purchase_succeeded.emit(catalog_id, reward)
	_analytics("iap_purchase_succeeded", {
		"product_id": catalog_id,
		"reward": reward,
		"mock": use_mock,
	})


func _fail_purchase(catalog_id: String, error: String) -> void:
	_purchasing = false
	_log("purchase FAIL: %s — %s" % [catalog_id, error])
	purchase_failed.emit(catalog_id, error)
	_analytics("iap_purchase_failed", {
		"product_id": catalog_id,
		"error": error,
		"mock": use_mock,
	})


func _cancel_purchase(catalog_id: String) -> void:
	_purchasing = false
	_log("purchase cancelled: %s" % catalog_id)
	purchase_cancelled.emit(catalog_id)
	_analytics("iap_purchase_cancelled", {"product_id": catalog_id, "mock": use_mock})


# ===========================================================================
# Belöningar → SaveManager / AdManager
# ===========================================================================

func _grant_reward(catalog_id: String) -> Dictionary:
	var product: Dictionary = _products.get(catalog_id, {})
	var reward: Dictionary = product.get("reward", {}).duplicate(true) if product.has("reward") else {}

	match catalog_id:
		ID_REMOVE_ADS:
			_apply_remove_ads()
			reward["ads_removed"] = true
		ID_COINS_500:
			var amount: int = int(reward.get("coins", 500))
			_apply_coins(amount)
			reward["coins"] = amount
		_:
			# Generisk: coins / ads_removed i reward-dict
			if reward.has("coins"):
				_apply_coins(int(reward["coins"]))
			if reward.get("ads_removed", false):
				_apply_remove_ads()

	return reward


func _apply_remove_ads() -> void:
	var sm := _save()
	if sm and sm.has_method("set_ads_removed"):
		sm.set_ads_removed(true)
	# AdManager läser are_ads_removed() från SaveManager vid varje show.
	_log("Remove Ads aktiverat")


func _apply_coins(amount: int) -> void:
	if amount <= 0:
		return
	var sm := _save()
	if sm and sm.has_method("add_coins"):
		sm.add_coins(amount)
	_log("+%d mynt från IAP" % amount)


func _ads_already_removed() -> bool:
	var sm := _save()
	if sm and sm.has_method("is_ads_removed"):
		return bool(sm.is_ads_removed())
	if sm and "ads_removed" in sm:
		return bool(sm.ads_removed)
	return false


# ===========================================================================
# Restore (viktigt för non-consumable på ny enhet)
# ===========================================================================

## Återställ engångsköp (Remove Ads). Consumables återställs inte.
func restore_purchases() -> void:
	_log("restore_purchases…")
	_analytics("iap_restore_started", {"mock": use_mock})
	if use_mock:
		# Mock: om ads_removed redan sparat — "restored"; annars tom lista.
		# (Riktig restore frågar Play. Mock kan inte hitta köp från andra enheter.)
		var restored: Array = []
		if _ads_already_removed():
			restored.append(ID_REMOVE_ADS)
		restore_finished.emit(restored)
		_analytics("iap_restore_finished", {"restored": restored, "mock": true})
		_log("MOCK restore: %s" % str(restored))
		return
	_native_restore()


## Debug: ge Remove Ads gratis (samma belöning som köp).
func debug_grant_remove_ads() -> void:
	_apply_remove_ads()
	purchase_succeeded.emit(ID_REMOVE_ADS, {"ads_removed": true, "debug": true})


## Debug: ge mynt-pack gratis.
func debug_grant_coins_500() -> void:
	_apply_coins(500)
	purchase_succeeded.emit(ID_COINS_500, {"coins": 500, "debug": true})


# ===========================================================================
# Native Play Billing hooks
# ===========================================================================
#
# Rekommenderat plugin (Godot 4 / Android):
#   GodotGooglePlayBilling
#   https://github.com/godotengine/godot-google-play-billing
#
# Ungefärligt flöde (kontrollera aktuell API):
#   1. BillingClient.start_connection()
#   2. query_product_details([PRODUCT_REMOVE_ADS, PRODUCT_COINS_500])
#   3. purchase(product_id)
#   4. acknowledge / consume
#   5. Vid success → _complete_purchase(catalog_id)
#

func _try_bind_native() -> bool:
	for path in ["/root/GodotGooglePlayBilling", "/root/GooglePlayBilling", "/root/BillingClient"]:
		var n := get_node_or_null(path)
		if n:
			_native = n
			_log("native billing bunden: %s" % path)
			return true
	if ClassDB.class_exists("GodotGooglePlayBilling"):
		_log("GodotGooglePlayBilling-klass finns — koppla autoload och sätt use_mock=false")
	_native = null
	return false


func _native_query_products() -> void:
	if _native == null:
		products_failed.emit("no_plugin")
		return
	# TODO: query product details, fyll _products med riktiga priser
	push_warning("[IAPManager] native query_products ej implementerad — använd mock")
	products_failed.emit("not_implemented")


func _native_purchase(catalog_id: String) -> void:
	if _native == null:
		_fail_purchase(catalog_id, "no_plugin")
		return
	var product := get_product(catalog_id)
	var play_id: String = str(product.get("product_id", catalog_id))
	# TODO: launch billing flow for play_id
	# On success → _complete_purchase(catalog_id)
	# On user cancel → _cancel_purchase(catalog_id)
	# On error → _fail_purchase(catalog_id, err)
	push_warning("[IAPManager] native purchase ej implementerad för %s" % play_id)
	_fail_purchase(catalog_id, "not_implemented")


func _native_restore() -> void:
	if _native == null:
		restore_finished.emit([])
		return
	# TODO: query purchases, för varje non-consumable owned → _apply_remove_ads()
	push_warning("[IAPManager] native restore ej implementerad")
	restore_finished.emit([])


# ===========================================================================
# Helpers
# ===========================================================================

func _save() -> Node:
	return get_node_or_null("/root/SaveManager")


func _analytics(event_name: String, payload: Dictionary = {}) -> void:
	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("log_event"):
		an.log_event(event_name, payload)


func _log(msg: String) -> void:
	if debug_log:
		print("[IAPManager] ", msg)


func get_status() -> Dictionary:
	return {
		"mock": use_mock,
		"ready": _ready_products,
		"purchasing": _purchasing,
		"ads_removed": _ads_already_removed(),
		"products": _products.keys(),
		"play_ids": {
			ID_REMOVE_ADS: PRODUCT_REMOVE_ADS,
			ID_COINS_500: PRODUCT_COINS_500,
		},
	}
