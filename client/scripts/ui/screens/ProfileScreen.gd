## ProfileScreen — Player Profile & Stats
##
## Displays:
##   - Anime avatar preview
##   - Display name, title, level, rank
##   - Lifetime stats (K/D, wins, playtime, favourite weapon)
##   - Season stats
##   - Edit avatar button (leads to Phase 6 avatar editor)
##   - Change display name

class_name ProfileScreen
extends Control

# ── Node References ────────────────────────────────────────────────────────────

@onready var avatar_preview:    TextureRect   = $Panel/AvatarPanel/AvatarTexture
@onready var display_name_lbl:  Label         = $Panel/InfoCol/NameRow/NameLabel
@onready var title_lbl:         Label         = $Panel/InfoCol/TitleLabel
@onready var level_lbl:         Label         = $Panel/InfoCol/LevelLabel
@onready var rank_lbl:          Label         = $Panel/InfoCol/RankLabel
@onready var xp_bar:            ProgressBar   = $Panel/InfoCol/XPBar
@onready var edit_name_btn:     AnimatedButton = $Panel/InfoCol/NameRow/EditBtn
@onready var edit_avatar_btn:   AnimatedButton = $Panel/AvatarPanel/EditAvatarBtn
@onready var stat_kills:        Label         = $Panel/StatsGrid/StatKills/Value
@onready var stat_deaths:       Label         = $Panel/StatsGrid/StatDeaths/Value
@onready var stat_wins:         Label         = $Panel/StatsGrid/StatWins/Value
@onready var stat_matches:      Label         = $Panel/StatsGrid/StatMatches/Value
@onready var stat_playtime:     Label         = $Panel/StatsGrid/StatPlaytime/Value
@onready var stat_fav_weapon:   Label         = $Panel/StatsGrid/StatFavWeapon/Value
@onready var back_btn:          AnimatedButton = $Panel/BackBtn
@onready var name_edit_row:     HBoxContainer = $Panel/InfoCol/NameEditRow
@onready var name_edit_field:   LineEdit      = $Panel/InfoCol/NameEditRow/NameField
@onready var name_confirm_btn:  AnimatedButton = $Panel/InfoCol/NameEditRow/ConfirmBtn
@onready var name_cancel_btn:   AnimatedButton = $Panel/InfoCol/NameEditRow/CancelBtn

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	back_btn.pressed.connect(UIManager.pop)
	edit_name_btn.pressed.connect(_show_name_editor)
	edit_avatar_btn.pressed.connect(_on_edit_avatar)
	name_confirm_btn.pressed.connect(_confirm_name_change)
	name_cancel_btn.pressed.connect(_hide_name_editor)
	name_edit_row.visible = false


func _setup(_data: Dictionary = {}) -> void:
	_populate()


# ── Private ────────────────────────────────────────────────────────────────────

func _populate() -> void:
	if not PlayerData.is_loaded():
		return

	display_name_lbl.text = PlayerData.display_name
	title_lbl.text        = PlayerData.title
	level_lbl.text        = "Level  %d" % PlayerData.level
	rank_lbl.text         = "Rank: %s" % _rank_name(PlayerData.stats.get("rank_tier", 0))

	var xp_for_next: int = PlayerData.level * 500
	xp_bar.max_value  = xp_for_next
	xp_bar.value      = PlayerData.xp % xp_for_next

	var stats := PlayerData.stats
	stat_kills.text    = str(stats.get("kills",    0))
	stat_deaths.text   = str(stats.get("deaths",   1))
	stat_wins.text     = str(stats.get("wins",     0))
	stat_matches.text  = str(stats.get("matches",  0))
	var minutes: int   = stats.get("playtime_seconds", 0) / 60
	stat_playtime.text = "%dh %dm" % [minutes / 60, minutes % 60]
	stat_fav_weapon.text = stats.get("fav_weapon", "—")


func _rank_name(tier: int) -> String:
	match tier:
		0: return "Bronze"
		1: return "Silver"
		2: return "Gold"
		3: return "Platinum"
		4: return "Diamond"
		5: return "Lumora"
		_: return "Unranked"


func _show_name_editor() -> void:
	name_edit_row.visible  = true
	edit_name_btn.visible  = false
	name_edit_field.text   = PlayerData.display_name
	name_edit_field.grab_focus()


func _hide_name_editor() -> void:
	name_edit_row.visible = false
	edit_name_btn.visible = true


func _confirm_name_change() -> void:
	var new_name: String = name_edit_field.text.strip_edges()
	if new_name.length() < 3 or new_name.length() > 24:
		UIManager.show_toast("Name must be 3–24 characters.")
		return
	PlayerData.display_name = new_name
	display_name_lbl.text   = new_name
	NetworkManager.send_ws("profile", { "action": "update_name", "name": new_name })
	_hide_name_editor()
	UIManager.show_toast("Display name updated!")


func _on_edit_avatar() -> void:
	UIManager.show_toast("Avatar editor available in Phase 6 (AI Avatar Generator).")
