extends Control
## Enkel IAP-butik: Remove Ads + mynt-pack.
## Använder IAPManager (mock som default).

const MENU_SCENE := "res://scenes/menus/MainMenu.tscn"

@onready var _title: Label = $Center/Panel/VBox/TitleLabel
@onready var _bank_label: Label = $Center/Panel/VBox/BankLabel
@onready var _ads_status: Label = $Center/Panel/VBox/AdsStatusLabel
@onready var _remove_ads_btn: Button = $Center/Panel/VBox/RemoveAdsButton
@onready var _coins_btn: Button = $Center/Panel/VBox/CoinsPackButton
@onready var _restore_btn: Button = $Center/Panel/VBox/RestoreButton
@onready var _status: Label = $Center/Panel/VBox/StatusLabel
@onready var _mock_hint: Label = $Center/Panel/VBox/MockHintLabel
@onready var _back_btn: Button = $Center/Panel/VBox/BackButton


func _ready() -> void:
	if (not OS.is_debug_build() or "--force-release-ui" in OS.get_cmdline_user_args()):
		get_tree().change_scene_to_file.call_deferred(MENU_SCENE)
		return
	if _remove_ads_btn:
		_remove_ads_btn.pressed.connect(_on_buy_remove_ads)
	if _coins_btn:
		_coins_btn.pressed.connect(_on_buy_coins)
	if _restore_btn:
		_restore_btn.pressed.connect(_on_restore)
	if _back_btn:
		_back_btn.pressed.connect(_on_back)

	var iap := _iap()
	if iap:
		if iap.has_signal("purchase_started"):
			iap.purchase_started.connect(_on_purchase_started)
		if iap.has_signal("purchase_succeeded"):
			iap.purchase_succeeded.connect(_on_purchase_succeeded)
		if iap.has_signal("purchase_failed"):
			iap.purchase_failed.connect(_on_purchase_failed)
		if iap.has_signal("purchase_cancelled"):
			iap.purchase_cancelled.connect(_on_purchase_cancelled)
		if iap.has_signal("restore_finished"):
			iap.restore_finished.connect(_on_restore_finished)
		if iap.has_signal("products_loaded"):
			iap.products_loaded.connect(func (_p: Array) -> void: _refresh_ui())

	_refresh_ui()
	if _back_btn:
		_back_btn.grab_focus()

	var an := get_node_or_null("/root/AnalyticsManager")
	if an and an.has_method("set_screen"):
		an.set_screen("iap_shop")
	Log.p("[IAPShop] redo")


func _refresh_ui() -> void:
	var bank := _bank()
	if _bank_label:
		_bank_label.text = "BANK  %d" % bank

	var ads_gone := _ads_removed()
	if _ads_status:
		_ads_status.text = "Ads: %s" % ("removed ✓" if ads_gone else "active")

	var iap := _iap()
	var mock := true
	if iap and "use_mock" in iap:
		mock = bool(iap.use_mock)
	if _mock_hint:
		_mock_hint.visible = mock and not (not OS.is_debug_build() or "--force-release-ui" in OS.get_cmdline_user_args())
		_mock_hint.text = "MOCK mode: purchases are free and simulated (see docs/IAP.md)"

	# Remove Ads
	if _remove_ads_btn:
		var price := "$2.99"
		if iap and iap.has_method("get_price_label"):
			price = str(iap.get_price_label("remove_ads"))
		if ads_gone:
			_remove_ads_btn.text = "Remove Ads — owned ✓"
			_remove_ads_btn.disabled = true
		else:
			_remove_ads_btn.text = "Remove Ads — %s" % price
			_remove_ads_btn.disabled = iap != null and iap.has_method("is_purchasing") and bool(iap.is_purchasing())

	# Coins pack
	if _coins_btn:
		var price2 := "$0.99"
		var coins_amt := 500
		if iap and iap.has_method("get_product"):
			var p: Dictionary = iap.get_product("coins_500")
			if not p.is_empty():
				price2 = str(p.get("price_label", price2))
				var rew: Variant = p.get("reward", {})
				if rew is Dictionary and rew.has("coins"):
					coins_amt = int(rew["coins"])
		_coins_btn.text = "+%d coins — %s" % [coins_amt, price2]
		_coins_btn.disabled = iap != null and iap.has_method("is_purchasing") and bool(iap.is_purchasing())


func _on_buy_remove_ads() -> void:
	_buy("remove_ads")


func _on_buy_coins() -> void:
	_buy("coins_500")


func _buy(catalog_id: String) -> void:
	var iap := _iap()
	if iap == null or not iap.has_method("purchase"):
		if _status:
			_status.text = "IAPManager missing"
		return
	if _status:
		_status.text = "Purchasing…"
	iap.purchase(catalog_id)


func _on_restore() -> void:
	var iap := _iap()
	if iap == null or not iap.has_method("restore_purchases"):
		return
	if _status:
		_status.text = "Restoring purchases…"
	iap.restore_purchases()


func _on_purchase_started(product_id: String) -> void:
	if _status:
		_status.text = "Purchasing %s…" % _title_for(product_id)
	_refresh_ui()


func _on_purchase_succeeded(product_id: String, reward: Dictionary) -> void:
	var msg := "Purchase successful!"
	if reward.get("ads_removed", false):
		msg = "Ads removed — thank you!"
	elif reward.has("coins"):
		msg = "+%d coins added to bank!" % int(reward["coins"])
	if _status:
		_status.text = msg
	_refresh_ui()
	Log.p("[IAPShop] success ", product_id, " ", reward)


func _on_purchase_failed(product_id: String, error: String) -> void:
	if _status:
		match error:
			"already_owned":
				_status.text = "You already own this."
			"busy":
				_status.text = "Please wait — purchase in progress."
			_:
				_status.text = "Purchase failed: %s" % error
	_refresh_ui()
	Log.p("[IAPShop] fail ", product_id, " ", error)


func _on_purchase_cancelled(product_id: String) -> void:
	if _status:
		_status.text = "Purchase cancelled."
	_refresh_ui()
	Log.p("[IAPShop] cancelled ", product_id)


func _on_restore_finished(restored_ids: Array) -> void:
	if _status:
		if restored_ids.is_empty():
			_status.text = "No purchases to restore (mock: local save only)."
		else:
			_status.text = "Restored: %s" % ", ".join(restored_ids)
	_refresh_ui()


func _on_back() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)


func _title_for(product_id: String) -> String:
	match product_id:
		"remove_ads":
			return "Remove Ads"
		"coins_500":
			return "Coin Pack"
		_:
			return product_id


func _bank() -> int:
	var sm := _save()
	if sm and sm.has_method("get_total_coins"):
		return int(sm.get_total_coins())
	return 0


func _ads_removed() -> bool:
	var sm := _save()
	if sm and sm.has_method("is_ads_removed"):
		return bool(sm.is_ads_removed())
	return false


func _iap() -> Node:
	return get_node_or_null("/root/IAPManager")


func _save() -> Node:
	return get_node_or_null("/root/SaveManager")
