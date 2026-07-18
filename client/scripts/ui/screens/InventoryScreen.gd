## InventoryScreen — Cosmetics Loadout Manager
##
## Grid-based inventory showing all unlocked cosmetics.
## Categories: Outfits, Hair, Eyes, Headwear, Accessories, Weapons Skins, Auras, Pets, Emotes, Trails
## Click an item to preview/equip it.

class_name InventoryScreen
extends Control

# ── Constants ──────────────────────────────────────────────────────────────────

const CATEGORIES: Array[String] = [
	"Outfit","Hair","Eyes","Headwear","Accessory",
	"Weapon Skin","Aura","Pet","Emote","Trail"
]

# ── Node References ────────────────────────────────────────────────────────────

@onready var category_tabs:   TabContainer    = $Panel/Tabs
@onready var item_grid:       GridContainer   = $Panel/Tabs/CurrentCat/Scroll/Grid
@onready var preview_panel:   PanelContainer  = $Panel/PreviewPanel
@onready var preview_name:    Label           = $Panel/PreviewPanel/VBox/ItemName
@onready var preview_rarity:  Label           = $Panel/PreviewPanel/VBox/Rarity
@onready var preview_desc:    Label           = $Panel/PreviewPanel/VBox/Desc
@onready var equip_btn:       AnimatedButton  = $Panel/PreviewPanel/VBox/EquipBtn
@onready var back_btn:        AnimatedButton  = $Panel/BackBtn
@onready var filter_label:    Label           = $Panel/FilterLabel

# ── State ──────────────────────────────────────────────────────────────────────

var _selected_item: Dictionary = {}
var _current_cat:   String     = "Outfit"

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	back_btn.pressed.connect(UIManager.pop)
	equip_btn.pressed.connect(_equip_selected)
	_build_category_tabs()


func _setup(_data: Dictionary = {}) -> void:
	_load_category(_current_cat)


# ── Private ────────────────────────────────────────────────────────────────────

func _build_category_tabs() -> void:
	for i in range(category_tabs.get_tab_count()):
		category_tabs.set_tab_title(i, CATEGORIES[i] if i < CATEGORIES.size() else "")
	category_tabs.tab_changed.connect(_on_tab_changed)


func _on_tab_changed(idx: int) -> void:
	if idx < CATEGORIES.size():
		_current_cat = CATEGORIES[idx]
		_load_category(_current_cat)


func _load_category(cat: String) -> void:
	for c in item_grid.get_children():
		c.queue_free()
	_selected_item = {}
	preview_panel.visible = false

	var inventory: Array = PlayerData.get_inventory_by_category(cat)
	filter_label.text = "%d items" % inventory.size()

	for item in inventory:
		var cell := _make_item_cell(item)
		item_grid.add_child(cell)


func _make_item_cell(item: Dictionary) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(90, 100)
	btn.tooltip_text        = item.get("name", "Item")

	# Rarity border colour
	var rarity: String = item.get("rarity", "common")
	var rarity_color: Color = _rarity_color(rarity)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.09, 0.18, 0.9)
	style.border_color = rarity_color
	style.border_width_left   = 2
	style.border_width_right  = 2
	style.border_width_top    = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left     = 6
	style.corner_radius_top_right    = 6
	style.corner_radius_bottom_left  = 6
	style.corner_radius_bottom_right = 6
	btn.add_theme_stylebox_override("normal", style)

	var lbl := Label.new()
	lbl.text = item.get("name","?")
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	btn.add_child(lbl)

	# Equipped indicator
	if PlayerData.is_cosmetic_equipped(item.get("id","")):
		var dot := ColorRect.new()
		dot.color = Color(0.2, 1.0, 0.4)
		dot.custom_minimum_size = Vector2(10, 10)
		dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		btn.add_child(dot)

	btn.pressed.connect(func(): _select_item(item))
	return btn


func _select_item(item: Dictionary) -> void:
	_selected_item    = item
	preview_panel.visible = true
	preview_name.text   = item.get("name",   "Unknown")
	preview_rarity.text = item.get("rarity", "common").capitalize()
	preview_desc.text   = item.get("desc",   "A cosmetic item.")
	equip_btn.text      = "Unequip" if PlayerData.is_cosmetic_equipped(item.get("id","")) else "Equip"


func _equip_selected() -> void:
	if _selected_item.is_empty():
		return
	var item_id: String = _selected_item.get("id","")
	var slot:    String = _selected_item.get("slot","outfit")
	if PlayerData.is_cosmetic_equipped(item_id):
		PlayerData.unequip_cosmetic(slot)
		equip_btn.text = "Equip"
	else:
		PlayerData.equip_cosmetic(slot, item_id)
		equip_btn.text = "Unequip"
	EventBus.cosmetic_equipped.emit(PlayerData.player_id, slot, item_id)
	NetworkManager.send_ws("customization", {
		"action": "equip",
		"slot":   slot,
		"item_id":item_id,
	})
	UIManager.show_toast("Equipped: %s" % _selected_item.get("name","?"))


func _rarity_color(rarity: String) -> Color:
	match rarity:
		"common":    return Color(0.7, 0.7, 0.7)
		"rare":      return Color(0.3, 0.6, 1.0)
		"epic":      return Color(0.8, 0.4, 1.0)
		"legendary": return Color(1.0, 0.75, 0.2)
		_:           return Color(0.5, 0.5, 0.5)
