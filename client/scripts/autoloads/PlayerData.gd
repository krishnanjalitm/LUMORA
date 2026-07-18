## PlayerData — Local Player Profile Cache
##
## Singleton (Autoload). Stores the authenticated player's profile data
## in memory and persists non-sensitive fields to a local config file.
## All network sync is handled by NetworkManager; this is the read cache.
##
## Data included:
##   • Identity (id, display_name, title)
##   • Avatar customization data
##   • Progression (level, xp, coins, crystals)
##   • Inventory reference IDs
##   • Settings mirror

extends Node

## ── Constants ─────────────────────────────────────────────────────────────────

const SAVE_FILE_PATH: String = "user://player_data.cfg"

## ── Signals ──────────────────────────────────────────────────────────────────

signal profile_loaded
signal profile_updated(field: String)
signal currency_changed(coins: int, crystals: int)

## ── Public Properties — Identity ──────────────────────────────────────────────

var player_id: String      = ""
var display_name: String   = "Guardian"
var title: String          = "Rookie"
var avatar_url: String     = ""   # Server-generated anime avatar URL
var profile_banner: String = "default"

## ── Public Properties — Progression ──────────────────────────────────────────

var level: int             = 1
var xp: int                = 0
var xp_to_next_level: int  = 1000
var coins: int             = 0
var crystals: int          = 0
var battle_pass_tier: int  = 0
var is_battle_pass_active: bool = false

## ── Public Properties — Customization ────────────────────────────────────────

## Avatar appearance data — all cosmetic, never affects gameplay
var avatar_data: Dictionary = {
	"face_shape"       : "default",
	"eye_shape"        : "default",
	"eye_color"        : "blue",
	"eyebrow_style"    : "default",
	"hair_style"       : "short_spiky",
	"hair_color"       : "black",
	"skin_tone"        : "medium",
	"has_glasses"      : false,
	"facial_hair"      : "none",
}

## Equipped cosmetics — slot → item_id
var equipped_cosmetics: Dictionary = {
	"outfit"    : "default_outfit",
	"jacket"    : "",
	"pants"     : "default_pants",
	"shoes"     : "default_shoes",
	"gloves"    : "",
	"mask"      : "",
	"scarf"     : "",
	"headphones": "",
	"backpack"  : "",
	"wings"     : "",
	"aura"      : "default_aura",
	"weapon_skin": "default",
	"trail"     : "",
	"pet"       : "",
	"emotes"    : [],
	"victory_anim": "default_victory",
}

## ── Public Properties — Stats ─────────────────────────────────────────────────

var stats: Dictionary = {
	"kills"      : 0,
	"deaths"     : 0,
	"wins"       : 0,
	"losses"     : 0,
	"matches"    : 0,
	"kd_ratio"   : 0.0,
	"win_rate"   : 0.0,
	"rank_points": 0,
	"rank_tier"  : "bronze",
}

## ── Private ───────────────────────────────────────────────────────────────────

var _is_loaded: bool = false
var _auth_token: String = ""

## ── Lifecycle ────────────────────────────────────────────────────────────────

func _ready() -> void:
	_load_from_disk()

## ── Public API ───────────────────────────────────────────────────────────────

## Populate player data from a server response dictionary.
func load_from_server(data: Dictionary) -> void:
	player_id       = data.get("id", "")
	display_name    = data.get("displayName", "Guardian")
	title           = data.get("title", "Rookie")
	avatar_url      = data.get("avatarUrl", "")
	profile_banner  = data.get("profileBanner", "default")
	level           = data.get("level", 1)
	xp              = data.get("xp", 0)
	xp_to_next_level = data.get("xpToNextLevel", 1000)
	coins           = data.get("coins", 0)
	crystals        = data.get("crystals", 0)
	battle_pass_tier = data.get("battlePassTier", 0)
	is_battle_pass_active = data.get("battlePassActive", false)

	if data.has("avatarData"):
		avatar_data.merge(data["avatarData"], true)
	if data.has("equippedCosmetics"):
		equipped_cosmetics.merge(data["equippedCosmetics"], true)
	if data.has("stats"):
		stats.merge(data["stats"], true)

	_auth_token = data.get("token", "")
	_is_loaded  = true
	_save_to_disk()
	profile_loaded.emit()


## Add XP and handle level-up.
func add_xp(amount: int, source: String = "") -> void:
	xp += amount
	EventBus.xp_gained.emit(player_id.hash(), amount, source)
	while xp >= xp_to_next_level:
		xp -= xp_to_next_level
		level += 1
		xp_to_next_level = _calculate_xp_to_next_level(level)
		EventBus.player_level_up.emit(player_id.hash(), level)
	profile_updated.emit("xp")


## Add or subtract coins.
func add_coins(amount: int) -> void:
	coins = maxi(0, coins + amount)
	EventBus.coins_gained.emit(player_id.hash(), amount)
	currency_changed.emit(coins, crystals)


## Add or subtract crystals.
func add_crystals(amount: int) -> void:
	crystals = maxi(0, crystals + amount)
	EventBus.crystals_gained.emit(player_id.hash(), amount)
	currency_changed.emit(coins, crystals)


## Equip a cosmetic item to a slot.
func equip_cosmetic(slot: String, item_id: String) -> void:
	if not equipped_cosmetics.has(slot):
		push_warning("[PlayerData] Unknown cosmetic slot: %s" % slot)
		return
	equipped_cosmetics[slot] = item_id
	EventBus.cosmetic_equipped.emit(player_id.hash(), slot, item_id)
	profile_updated.emit("cosmetics")
	_save_to_disk()


## Returns the JWT auth token (for outgoing HTTP requests).
func get_auth_token() -> String:
	return _auth_token


## Return all inventory items belonging to a category.
func get_inventory_by_category(category: String) -> Array:
	## In a full implementation this queries the server-synced inventory cache.
	## Returns placeholder data so screens can render without a server call.
	var sample_items := [
		{ "id": category.to_lower() + "_item_1", "name": category + " Alpha",   "rarity": "common",    "slot": category.to_lower(), "desc": "A common cosmetic item." },
		{ "id": category.to_lower() + "_item_2", "name": category + " Beta",    "rarity": "rare",      "slot": category.to_lower(), "desc": "A rare cosmetic item." },
		{ "id": category.to_lower() + "_item_3", "name": category + " Gamma",   "rarity": "epic",      "slot": category.to_lower(), "desc": "An epic cosmetic item." },
		{ "id": category.to_lower() + "_item_4", "name": category + " Omega",   "rarity": "legendary", "slot": category.to_lower(), "desc": "A legendary cosmetic item." },
	]
	return sample_items


## Check whether a cosmetic item is currently equipped.
func is_cosmetic_equipped(item_id: String) -> bool:
	for slot in equipped_cosmetics:
		var val = equipped_cosmetics[slot]
		if val is String and val == item_id:
			return true
		if val is Array and item_id in val:
			return true
	return false


## Unequip a cosmetic from a slot.
func unequip_cosmetic(slot: String) -> void:
	if equipped_cosmetics.has(slot):
		equipped_cosmetics[slot] = ""
		profile_updated.emit("cosmetics")
		_save_to_disk()


## Clear all local data (logout).
func clear() -> void:
	player_id       = ""
	display_name    = "Guardian"
	title           = "Rookie"
	avatar_url      = ""
	level           = 1
	xp              = 0
	coins           = 0
	crystals        = 0
	battle_pass_tier= 0
	stats           = {}
	_is_loaded      = false
	_auth_token     = ""


## Set a new auth token (called after refresh).
func set_auth_token(token: String) -> void:
	_auth_token = token


## Returns true if the player profile has been loaded from server.
func is_loaded() -> bool:
	return _is_loaded

## ── Private Helpers ──────────────────────────────────────────────────────────

func _calculate_xp_to_next_level(current_level: int) -> int:
	# Gentle curve: 1000 base + 150 per level
	return 1000 + (current_level - 1) * 150


func _save_to_disk() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("identity", "display_name",   display_name)
	cfg.set_value("identity", "title",          title)
	cfg.set_value("identity", "avatar_url",     avatar_url)
	cfg.set_value("progression", "level",       level)
	cfg.set_value("progression", "xp",          xp)
	cfg.set_value("progression", "coins",       coins)
	cfg.set_value("progression", "crystals",    crystals)
	cfg.set_value("avatar", "data",             avatar_data)
	cfg.set_value("cosmetics", "equipped",      equipped_cosmetics)
	cfg.save(SAVE_FILE_PATH)


func _load_from_disk() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_FILE_PATH) != OK:
		return   # No local save yet

	display_name  = cfg.get_value("identity",    "display_name",  "Guardian")
	title         = cfg.get_value("identity",    "title",         "Rookie")
	avatar_url    = cfg.get_value("identity",    "avatar_url",    "")
	level         = cfg.get_value("progression", "level",         1)
	xp            = cfg.get_value("progression", "xp",            0)
	coins         = cfg.get_value("progression", "coins",         0)
	crystals      = cfg.get_value("progression", "crystals",      0)
	avatar_data.merge(cfg.get_value("avatar",    "data",          {}), true)
	equipped_cosmetics.merge(cfg.get_value("cosmetics", "equipped", {}), true)
