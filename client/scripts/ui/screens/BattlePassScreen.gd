## BattlePassScreen — Season Battle Pass Progression
##
## Shows:
##   - Season name & time remaining
##   - Current tier progress bar
##   - Reward track (scrollable horizontal strip)
##   - Free vs Premium tier rewards
##   - Unlock Premium button

class_name BattlePassScreen
extends Control

# ── Constants ──────────────────────────────────────────────────────────────────

const TOTAL_TIERS: int = 50

# ── Node References ────────────────────────────────────────────────────────────

@onready var season_label:    Label         = $Panel/Header/SeasonLabel
@onready var timer_label:     Label         = $Panel/Header/TimerLabel
@onready var tier_label:      Label         = $Panel/ProgressBar/TierLabel
@onready var xp_bar:          ProgressBar   = $Panel/ProgressBar/XPBar
@onready var xp_label:        Label         = $Panel/ProgressBar/XPLabel
@onready var reward_track:    HBoxContainer = $Panel/TrackScroll/HBoxContainer
@onready var premium_btn:     AnimatedButton = $Panel/PremiumBtn
@onready var back_btn:        AnimatedButton = $Panel/BackBtn
@onready var premium_badge:   Label         = $Panel/Header/PremiumBadge

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	back_btn.pressed.connect(UIManager.pop)
	premium_btn.pressed.connect(_on_buy_premium)


func _setup(_data: Dictionary = {}) -> void:
	_populate()


# ── Private ────────────────────────────────────────────────────────────────────

func _populate() -> void:
	season_label.text = "Season 1: The Great Fracture"
	timer_label.text  = "42 days remaining"

	var current_tier: int = PlayerData.battle_pass_tier
	var has_premium:  bool = PlayerData.stats.get("has_premium", false)

	tier_label.text = "Tier %d / %d" % [current_tier, TOTAL_TIERS]
	xp_bar.max_value = 1000
	xp_bar.value     = (PlayerData.xp % 1000)
	xp_label.text    = "%d / 1000 XP to next tier" % (PlayerData.xp % 1000)

	premium_badge.visible = has_premium
	premium_btn.visible   = not has_premium

	_build_reward_track(current_tier, has_premium)


func _build_reward_track(current_tier: int, has_premium: bool) -> void:
	for c in reward_track.get_children():
		c.queue_free()

	for i in range(1, TOTAL_TIERS + 1):
		var card := _make_tier_card(i, current_tier, has_premium)
		reward_track.add_child(card)


func _make_tier_card(tier: int, current_tier: int, has_premium: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(90, 140)

	var unlocked: bool = tier <= current_tier
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.20, 0.35, 0.55, 0.9) if unlocked else Color(0.07, 0.09, 0.18, 0.85)
	style.border_color = Color(0.4, 0.85, 1.0) if tier == current_tier else Color(0.25, 0.35, 0.55)
	style.border_width_top = 2; style.border_width_bottom = 2
	style.border_width_left = 2; style.border_width_right = 2
	style.corner_radius_top_left     = 8
	style.corner_radius_top_right    = 8
	style.corner_radius_bottom_left  = 8
	style.corner_radius_bottom_right = 8
	panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER

	var tier_lbl := Label.new()
	tier_lbl.text = "T%d" % tier
	tier_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tier_lbl.add_theme_font_size_override("font_size", 13)

	var free_lbl := Label.new()
	free_lbl.text = _tier_reward_name(tier, false)
	free_lbl.add_theme_font_size_override("font_size", 10)
	free_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	free_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD

	var prem_row := HBoxContainer.new()
	var lock_lbl := Label.new()
	lock_lbl.text = "🔒" if not has_premium else ""
	lock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var prem_lbl := Label.new()
	prem_lbl.text = _tier_reward_name(tier, true)
	prem_lbl.add_theme_font_size_override("font_size", 10)
	prem_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	prem_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prem_row.add_child(lock_lbl)
	prem_row.add_child(prem_lbl)

	vbox.add_child(tier_lbl)
	vbox.add_child(free_lbl)
	vbox.add_child(prem_row)
	panel.add_child(vbox)
	return panel


func _tier_reward_name(tier: int, premium: bool) -> String:
	## Deterministic fake names until server provides real data
	var free_rewards  := ["100🪙","Title","200🪙","Trail","300🪙","Emote","500🪙","Hair","800🪙","Outfit"]
	var prem_rewards  := ["200🪙","Aura","Outfit","500🪙","VFX","Weapon Skin","Pet","1000🪙","Avatar","Legendary"]
	var list := prem_rewards if premium else free_rewards
	return list[(tier - 1) % list.size()]


func _on_buy_premium() -> void:
	NetworkManager.send_ws("shop", { "action": "buy_premium_pass" })
	UIManager.show_toast("Premium Pass activated! Season rewards unlocked.")
	premium_btn.visible   = false
	premium_badge.visible = true
	PlayerData.stats["has_premium"] = true
