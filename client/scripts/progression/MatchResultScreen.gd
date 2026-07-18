## MatchResultScreen — Post-Match Score Summary
##
## Shows after every match:
##   - Winner/Loser result banner
##   - Final scores / team scores
##   - Player performance (kills/deaths/damage/assists)
##   - XP & coins earned with animated counters
##   - Rank point change
##   - AI Coach tip
##   - Next-action buttons (Play Again / Main Menu)

class_name MatchResultScreen
extends Control

# ── Node References ────────────────────────────────────────────────────────────

@onready var result_banner:  Label         = $Panel/ResultBanner
@onready var score_label:    Label         = $Panel/ScoreRow/ScoreLabel
@onready var xp_label:       Label         = $Panel/RewardsRow/XPLabel
@onready var coins_label:    Label         = $Panel/RewardsRow/CoinsLabel
@onready var rp_label:       Label         = $Panel/RewardsRow/RPLabel
@onready var stats_list:     VBoxContainer = $Panel/StatsList
@onready var coach_tip:      Label         = $Panel/CoachTip
@onready var play_again_btn: AnimatedButton = $Panel/ButtonRow/PlayAgainBtn
@onready var lobby_btn:      AnimatedButton = $Panel/ButtonRow/LobbyBtn
@onready var xp_bar:         ProgressBar   = $Panel/XPBarRow/XPBar
@onready var xp_bar_label:   Label         = $Panel/XPBarRow/Label

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	play_again_btn.pressed.connect(func(): UIManager.replace("room_browser"))
	lobby_btn.pressed.connect(func():
		UIManager.close_all()
		SceneManager.goto("res://scenes/lobby/LobbyWorld.tscn")
	)
	ProgressionManager.level_up_animation.connect(_on_level_up)
	ProgressionManager.rank_up_animation.connect(_on_rank_up)


func _setup(data: Dictionary = {}) -> void:
	_populate(data)


# ── Private ────────────────────────────────────────────────────────────────────

func _populate(data: Dictionary) -> void:
	var is_winner: bool = data.get("is_winner", false)
	var xp_earned: int  = data.get("xp_earned", 0)
	var coins:     int  = data.get("coins_earned", 0)
	var rp_delta:  int  = data.get("rp_delta", 0)

	## Banner
	result_banner.text = "VICTORY!" if is_winner else "DEFEAT"
	result_banner.add_theme_color_override(
		"font_color",
		Color(1.0, 0.85, 0.2) if is_winner else Color(0.9, 0.35, 0.35)
	)

	score_label.text  = "Mode: %s   Map: %s" % [data.get("mode","?"), data.get("map","?")]

	## Animate reward counters
	if not SettingsManager.reduce_motion:
		_animate_counter(xp_label,    "+%d XP",     xp_earned,  0.8)
		_animate_counter(coins_label, "+%d Coins",  coins,       0.8)
		_animate_rp(rp_delta)
	else:
		xp_label.text    = "+%d XP"    % xp_earned
		coins_label.text = "+%d Coins" % coins
		_show_rp(rp_delta)

	## Build per-player stats
	var players: Array = data.get("players",[])
	_build_stats_list(players)

	## XP bar progress
	var xp_to_next: int = PlayerData.level * XP_PER_LEVEL_BASE
	xp_bar.max_value    = xp_to_next
	xp_bar.value        = PlayerData.xp % xp_to_next
	xp_bar_label.text   = "Level %d  —  %d/%d XP" % [PlayerData.level, PlayerData.xp % xp_to_next, xp_to_next]

	## AI Coach
	AICoach.coaching_tip_ready.connect(func(tip, _cat): coach_tip.text = "💡 " + tip, CONNECT_ONE_SHOT)
	AICoach.request_coaching_tip()


func _build_stats_list(players: Array) -> void:
	for c in stats_list.get_children():
		c.queue_free()

	## Header row
	var header := _make_stat_row("Player", "K", "D", "Dmg", true)
	stats_list.add_child(header)

	for p in players:
		var row := _make_stat_row(
			p.get("name","?"),
			str(p.get("kills",0)),
			str(p.get("deaths",0)),
			str(int(p.get("damage",0.0))),
			p.get("player_id","") == PlayerData.player_id
		)
		stats_list.add_child(row)


func _make_stat_row(name_text: String, k: String, d: String, dmg: String, highlight: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 36)

	var name_lbl := Label.new()
	name_lbl.text = name_text
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if highlight:
		name_lbl.add_theme_color_override("font_color", Color(0.4, 0.85, 1.0))

	for val in [k, d, dmg]:
		var lbl := Label.new()
		lbl.text = val
		lbl.custom_minimum_size = Vector2(60, 0)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(lbl)

	row.add_child(name_lbl)
	return row


func _animate_counter(label: Label, format: String, target: int, duration: float) -> void:
	var tween := create_tween()
	tween.tween_method(func(v: int): label.text = format % v, 0, target, duration)


func _animate_rp(delta: int) -> void:
	var sign_str: String = "+" if delta >= 0 else ""
	rp_label.text = "RP: %s%d" % [sign_str, delta]
	rp_label.add_theme_color_override("font_color",
		Color(0.2, 1.0, 0.4) if delta >= 0 else Color(1.0, 0.35, 0.35))


func _show_rp(delta: int) -> void:
	_animate_rp(delta)


func _on_level_up(new_level: int) -> void:
	UIManager.show_toast("⬆ LEVEL UP! Now Level %d!" % new_level)
	result_banner.text = "LEVEL UP! ⬆\n" + result_banner.text


func _on_rank_up(new_rank: String) -> void:
	UIManager.show_toast("⬆ RANK UP! Now %s!" % new_rank)


const XP_PER_LEVEL_BASE := 500
