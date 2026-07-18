## ShopScreen — Cosmetics Shop
##
## Displays featured items, bundle deals, and a full catalogue.
## All items are cosmetic only — never pay-to-win.
## Supports Coins (earned in-game) and Crystals (premium currency).

class_name ShopScreen
extends Control

# ── Node References ────────────────────────────────────────────name────────────

@onready var featured_container: HBoxContainer = $Panel/FeaturedRow/Items
@onready var catalogue_list:     VBoxContainer = $Panel/Catalogue/Scroll/List
@onready var category_filter:    OptionButton  = $Panel/FilterBar/CategoryFilter
@onready var coins_label:        Label         = $Panel/CurrencyBar/CoinsLabel
@onready var crystals_label:     Label         = $Panel/CurrencyBar/CrystalsLabel
@onready var detail_panel:       PanelContainer = $Panel/DetailPanel
@onready var detail_name:        Label         = $Panel/DetailPanel/VBox/Name
@onready var detail_price:       Label         = $Panel/DetailPanel/VBox/Price
@onready var detail_desc:        Label         = $Panel/DetailPanel/VBox/Desc
@onready var buy_btn:            AnimatedButton = $Panel/DetailPanel/VBox/BuyBtn
@onready var back_btn:           AnimatedButton = $Panel/BackBtn
@onready var loading_label:      Label         = $Panel/LoadingLabel

# ── State ──────────────────────────────────────────────────────────────────────

var _shop_data:      Dictionary = { "featured": [], "catalogue": [] }
var _selected_item:  Dictionary = {}

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	back_btn.pressed.connect(UIManager.pop)
	buy_btn.pressed.connect(_on_buy)
	detail_panel.visible = false
	_populate_currency()
	_fetch_shop()


func _setup(_data: Dictionary = {}) -> void:
	_populate_currency()


# ── Private ────────────────────────────────────────────────────────────────────

func _populate_currency() -> void:
	coins_label.text    = "🪙 %d" % PlayerData.coins
	crystals_label.text = "💎 %d" % PlayerData.crystals


func _fetch_shop() -> void:
	loading_label.visible = true
	loading_label.text    = "Loading shop…"
	NetworkManager.send_ws("shop", { "action": "get_shop" })
	## Response is received via _on_ws in NetworkManager; we fake a local callback here:
	NetworkManager.message_received.connect(_on_ws_message, CONNECT_ONE_SHOT)


func _on_ws_message(channel: String, data: Dictionary) -> void:
	if channel != "shop":
		return
	_shop_data = data
	loading_label.visible = false
	_build_featured(data.get("featured", []))
	_build_catalogue(data.get("catalogue", []))


func _build_featured(items: Array) -> void:
	for c in featured_container.get_children():
		c.queue_free()
	for item in items:
		featured_container.add_child(_make_featured_card(item))


func _build_catalogue(items: Array) -> void:
	for c in catalogue_list.get_children():
		c.queue_free()
	for item in items:
		catalogue_list.add_child(_make_catalogue_row(item))


func _make_featured_card(item: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(160, 200)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.10, 0.22, 0.92)
	style.border_color = _rarity_color(item.get("rarity","common"))
	style.border_width_top = 2; style.border_width_bottom = 2
	style.border_width_left = 2; style.border_width_right = 2
	style.corner_radius_top_left     = 10
	style.corner_radius_top_right    = 10
	style.corner_radius_bottom_left  = 10
	style.corner_radius_bottom_right = 10
	panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	var name_lbl := Label.new()
	name_lbl.text = item.get("name","Item")
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var price_lbl := Label.new()
	var price: int    = item.get("price", 0)
	var currency: String = item.get("currency","coins")
	price_lbl.text    = ("%s %d" % ["🪙" if currency == "coins" else "💎", price])
	price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3) if currency == "coins" else Color(0.5, 0.85, 1.0))

	var btn := AnimatedButton.new()
	btn.text = "BUY"
	btn.pressed.connect(func(): _select_item(item))

	vbox.add_child(name_lbl)
	vbox.add_child(price_lbl)
	vbox.add_child(btn)
	panel.add_child(vbox)
	return panel


func _make_catalogue_row(item: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 56)

	var name_lbl := Label.new()
	name_lbl.text = item.get("name","Item")
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var rarity_lbl := Label.new()
	rarity_lbl.text = item.get("rarity","common").capitalize()
	rarity_lbl.add_theme_color_override("font_color", _rarity_color(item.get("rarity","common")))

	var price_lbl := Label.new()
	var currency: String = item.get("currency","coins")
	price_lbl.text = "%s %d" % ["🪙" if currency == "coins" else "💎", item.get("price",0)]
	price_lbl.custom_minimum_size = Vector2(80, 0)

	var buy_btn := AnimatedButton.new()
	buy_btn.text = "Buy"
	buy_btn.pressed.connect(func(): _select_item(item))

	row.add_child(name_lbl)
	row.add_child(rarity_lbl)
	row.add_child(price_lbl)
	row.add_child(buy_btn)
	return row


func _select_item(item: Dictionary) -> void:
	_selected_item     = item
	detail_panel.visible = true
	detail_name.text   = item.get("name","?")
	detail_desc.text   = item.get("desc","A cosmetic item.")
	var currency: String = item.get("currency","coins")
	detail_price.text  = "%s %d" % ["🪙" if currency == "coins" else "💎", item.get("price",0)]


func _on_buy() -> void:
	if _selected_item.is_empty():
		return
	var item_id:  String = _selected_item.get("id","")
	var price:    int    = _selected_item.get("price",0)
	var currency: String = _selected_item.get("currency","coins")

	if currency == "coins" and PlayerData.coins < price:
		UIManager.show_toast("Not enough Coins!")
		return
	if currency == "crystals" and PlayerData.crystals < price:
		UIManager.show_toast("Not enough Crystals!")
		return

	NetworkManager.send_ws("shop", { "action": "buy", "item_id": item_id })
	UIManager.show_toast("Purchased: %s" % _selected_item.get("name","?"))
	detail_panel.visible = false
	EventBus.cosmetic_purchased.emit(item_id)


func _rarity_color(rarity: String) -> Color:
	match rarity:
		"common":    return Color(0.7, 0.7, 0.7)
		"rare":      return Color(0.3, 0.6, 1.0)
		"epic":      return Color(0.8, 0.4, 1.0)
		"legendary": return Color(1.0, 0.75, 0.2)
		_:           return Color(0.5, 0.5, 0.5)
