## CosmeticDatabase — In-Memory Cosmetic Item Registry
##
## Singleton containing all cosmetic item definitions.
## Items are loaded from server once authenticated, then cached locally.
## This file provides fallback/demo data and the query API.

class_name CosmeticDatabase
extends Node

# ── Item Definition ────────────────────────────────────────────────────────────

## Category enum matches InventoryScreen.CATEGORIES
const CATEGORY_OUTFIT      := "Outfit"
const CATEGORY_HAIR        := "Hair"
const CATEGORY_EYES        := "Eyes"
const CATEGORY_HEADWEAR    := "Headwear"
const CATEGORY_ACCESSORY   := "Accessory"
const CATEGORY_WEAPON_SKIN := "Weapon Skin"
const CATEGORY_AURA        := "Aura"
const CATEGORY_PET         := "Pet"
const CATEGORY_EMOTE       := "Emote"
const CATEGORY_TRAIL       := "Trail"

# ── Signals ────────────────────────────────────────────────────────────────────

signal database_loaded
signal item_purchased(item_id: String)
signal item_equipped(slot: String, item_id: String)

# ── State ──────────────────────────────────────────────────────────────────────

var _items:    Dictionary = {}   ## item_id → ItemDef
var _loaded:   bool       = false

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_seed_default_items()
	## Request live catalogue once authenticated
	EventBus.server_connected.connect(_fetch_from_server)


# ── Public API ─────────────────────────────────────────────────────────────────

## Get item definition by ID.
func get_item(item_id: String) -> Dictionary:
	return _items.get(item_id, {})


## Get all items in a category, filtered by ownership.
func get_owned_items(category: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var owned_ids: Array = PlayerData.stats.get("owned_items", [])
	for id in _items:
		var item: Dictionary = _items[id]
		if item.get("category","") == category and (id in owned_ids or item.get("free", false)):
			result.append(item)
	return result


## Get all items in a category (for shop display).
func get_all_items(category: String = "") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in _items:
		if category.is_empty() or _items[id].get("category","") == category:
			result.append(_items[id])
	return result


## Mark an item as owned locally (after purchase/unlock).
func mark_owned(item_id: String) -> void:
	var owned: Array = PlayerData.stats.get("owned_items", [])
	if item_id not in owned:
		owned.append(item_id)
		PlayerData.stats["owned_items"] = owned


## Load items from server response.
func load_from_server(items: Array) -> void:
	for item in items:
		_items[item.get("id","")] = item
	_loaded = true
	database_loaded.emit()


## Is the database loaded from server?
func is_loaded() -> bool:
	return _loaded


# ── Private ────────────────────────────────────────────────────────────────────

func _fetch_from_server() -> void:
	NetworkManager.send_ws("shop", { "action": "get_catalogue" })
	NetworkManager.message_received.connect(_on_ws, CONNECT_ONE_SHOT)


func _on_ws(channel: String, data: Dictionary) -> void:
	if channel == "shop" and data.get("action","") == "catalogue":
		load_from_server(data.get("items",[]))


func _seed_default_items() -> void:
	var defaults: Array[Dictionary] = [
		## Outfits
		{ "id":"default_outfit",    "name":"Guardian Uniform",    "category":CATEGORY_OUTFIT,      "rarity":"common",    "slot":"outfit",     "free":true,  "price":0,    "currency":"coins",    "desc":"The classic Guardian uniform." },
		{ "id":"shadow_outfit",     "name":"Shadow Cloak",        "category":CATEGORY_OUTFIT,      "rarity":"rare",      "slot":"outfit",     "free":false, "price":800,  "currency":"coins",    "desc":"Dark fabric woven with shadow energy." },
		{ "id":"sakura_outfit",     "name":"Sakura Blossom",      "category":CATEGORY_OUTFIT,      "rarity":"epic",      "slot":"outfit",     "free":false, "price":1200, "currency":"coins",    "desc":"Pink and white petals adorn every seam." },
		{ "id":"void_guardian",     "name":"Void Walker",         "category":CATEGORY_OUTFIT,      "rarity":"legendary", "slot":"outfit",     "free":false, "price":400,  "currency":"crystals", "desc":"An ancient guardian of the void realm." },
		## Hair
		{ "id":"hair_spiky_black",  "name":"Spiky Black",         "category":CATEGORY_HAIR,        "rarity":"common",    "slot":"hair",       "free":true,  "price":0,    "currency":"coins",    "desc":"Sharp spikes with natural black colour." },
		{ "id":"hair_silver_long",  "name":"Silver Flow",         "category":CATEGORY_HAIR,        "rarity":"rare",      "slot":"hair",       "free":false, "price":600,  "currency":"coins",    "desc":"Long flowing silver hair." },
		{ "id":"hair_rainbow",      "name":"Rainbow Storm",       "category":CATEGORY_HAIR,        "rarity":"legendary", "slot":"hair",       "free":false, "price":600,  "currency":"crystals", "desc":"Every strand shimmers in rainbow hues." },
		## Auras
		{ "id":"default_aura",      "name":"Guardian Aura",       "category":CATEGORY_AURA,        "rarity":"common",    "slot":"aura",       "free":true,  "price":0,    "currency":"coins",    "desc":"Soft blue guardian energy." },
		{ "id":"aura_fire",         "name":"Flame Aura",          "category":CATEGORY_AURA,        "rarity":"rare",      "slot":"aura",       "free":false, "price":700,  "currency":"coins",    "desc":"Crackling fire dances around you." },
		{ "id":"aura_void",         "name":"Void Aura",           "category":CATEGORY_AURA,        "rarity":"epic",      "slot":"aura",       "free":false, "price":300,  "currency":"crystals", "desc":"Dark energy with occasional voids." },
		{ "id":"aura_lumora",       "name":"Lumora Crown",        "category":CATEGORY_AURA,        "rarity":"legendary", "slot":"aura",       "free":false, "price":800,  "currency":"crystals", "desc":"The golden aura of Lumora Legends." },
		## Pets
		{ "id":"pet_none",          "name":"No Pet",              "category":CATEGORY_PET,         "rarity":"common",    "slot":"pet",        "free":true,  "price":0,    "currency":"coins",    "desc":"No companion." },
		{ "id":"pet_mini_dragon",   "name":"Mini Dragon",         "category":CATEGORY_PET,         "rarity":"epic",      "slot":"pet",        "free":false, "price":500,  "currency":"crystals", "desc":"A tiny blue dragon that follows you." },
		{ "id":"pet_fox",           "name":"Spirit Fox",          "category":CATEGORY_PET,         "rarity":"rare",      "slot":"pet",        "free":false, "price":900,  "currency":"coins",    "desc":"A glowing white fox spirit." },
		{ "id":"pet_robot",         "name":"Nano Robot",          "category":CATEGORY_PET,         "rarity":"rare",      "slot":"pet",        "free":false, "price":850,  "currency":"coins",    "desc":"A floating repair drone companion." },
		## Trails
		{ "id":"trail_none",        "name":"No Trail",            "category":CATEGORY_TRAIL,       "rarity":"common",    "slot":"trail",      "free":true,  "price":0,    "currency":"coins",    "desc":"No movement trail." },
		{ "id":"trail_stars",       "name":"Star Trail",          "category":CATEGORY_TRAIL,       "rarity":"rare",      "slot":"trail",      "free":false, "price":750,  "currency":"coins",    "desc":"Tiny stars follow your every move." },
		{ "id":"trail_fire",        "name":"Fire Trail",          "category":CATEGORY_TRAIL,       "rarity":"epic",      "slot":"trail",      "free":false, "price":250,  "currency":"crystals", "desc":"Leave a blaze behind you." },
		## Emotes
		{ "id":"emote_wave",        "name":"Wave",                "category":CATEGORY_EMOTE,       "rarity":"common",    "slot":"emotes",     "free":true,  "price":0,    "currency":"coins",    "desc":"A friendly wave." },
		{ "id":"emote_dance",       "name":"Victory Dance",       "category":CATEGORY_EMOTE,       "rarity":"rare",      "slot":"emotes",     "free":false, "price":400,  "currency":"coins",    "desc":"Break into a celebration dance." },
		{ "id":"emote_heart",       "name":"Heart",               "category":CATEGORY_EMOTE,       "rarity":"common",    "slot":"emotes",     "free":true,  "price":0,    "currency":"coins",    "desc":"Form a heart with your hands." },
		## Weapon Skins
		{ "id":"default_skin",      "name":"Standard",            "category":CATEGORY_WEAPON_SKIN, "rarity":"common",    "slot":"weapon_skin","free":true,  "price":0,    "currency":"coins",    "desc":"Standard issue weapon skin." },
		{ "id":"skin_neon",         "name":"Neon Edge",           "category":CATEGORY_WEAPON_SKIN, "rarity":"rare",      "slot":"weapon_skin","free":false, "price":950,  "currency":"coins",    "desc":"Electric neon weapon wrap." },
		{ "id":"skin_void",         "name":"Void Wrap",           "category":CATEGORY_WEAPON_SKIN, "rarity":"legendary", "slot":"weapon_skin","free":false, "price":400,  "currency":"crystals", "desc":"Darkness itself wraps your weapon." },
		## Headwear
		{ "id":"headwear_none",     "name":"None",                "category":CATEGORY_HEADWEAR,    "rarity":"common",    "slot":"headwear",   "free":true,  "price":0,    "currency":"coins",    "desc":"No headwear." },
		{ "id":"headphones_cyber",  "name":"Cyber Headphones",    "category":CATEGORY_HEADWEAR,    "rarity":"rare",      "slot":"headwear",   "free":false, "price":700,  "currency":"coins",    "desc":"Glowing cyan headphones." },
		{ "id":"cat_ears",          "name":"Cat Ears",            "category":CATEGORY_HEADWEAR,    "rarity":"common",    "slot":"headwear",   "free":false, "price":300,  "currency":"coins",    "desc":"Soft fuzzy cat ears." },
	]
	for item in defaults:
		_items[item.id] = item
