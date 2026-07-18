## AchievementsScreen — Achievements, Daily & Weekly Missions
##
## Tabs:
##   Achievements — all-time unlockable badges
##   Daily        — resets every 24 h
##   Weekly       — resets every 7 days
##   Season       — season-exclusive challenges

class_name AchievementsScreen
extends Control

# ── Node References ────────────────────────────────────────────────────────────

@onready var tab_bar:     TabContainer  = $Panel/Tabs
@onready var list:        VBoxContainer = $Panel/Tabs/CurrentTab/Scroll/List
@onready var back_btn:    AnimatedButton = $Panel/BackBtn
@onready var total_lbl:   Label         = $Panel/Header/TotalLabel

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	back_btn.pressed.connect(UIManager.pop)
	tab_bar.tab_changed.connect(_on_tab_changed)


func _setup(_data: Dictionary = {}) -> void:
	_load_tab(0)


# ── Private ────────────────────────────────────────────────────────────────────

func _on_tab_changed(idx: int) -> void:
	_load_tab(idx)


func _load_tab(idx: int) -> void:
	for c in list.get_children():
		c.queue_free()

	match idx:
		0: _build_achievements()
		1: _build_missions("daily")
		2: _build_missions("weekly")
		3: _build_missions("season")


func _build_achievements() -> void:
	var achievements := [
		{ "id": "first_blood",     "name": "First Blood",       "desc": "Get your first kill.",                "xp": 100,  "unlocked": true  },
		{ "id": "win_streak_5",    "name": "On A Roll",         "desc": "Win 5 matches in a row.",             "xp": 500,  "unlocked": false },
		{ "id": "grapple_master",  "name": "Spider Guardian",   "desc": "Use the grapple hook 100 times.",     "xp": 300,  "unlocked": false },
		{ "id": "jetpack_air_time","name": "Sky Rider",         "desc": "Spend 60 minutes airborne.",          "xp": 400,  "unlocked": false },
		{ "id": "weapon_master",   "name": "Weapon Master",     "desc": "Get a kill with every weapon.",       "xp": 1000, "unlocked": false },
		{ "id": "social_butterfly","name": "Social Butterfly",  "desc": "Add 5 friends.",                      "xp": 200,  "unlocked": false },
		{ "id": "guild_founder",   "name": "Guild Founder",     "desc": "Create a guild.",                     "xp": 500,  "unlocked": false },
		{ "id": "rank_gold",       "name": "Gold Guardian",     "desc": "Reach Gold rank.",                    "xp": 800,  "unlocked": false },
		{ "id": "all_maps",        "name": "World Traveller",   "desc": "Play on all 10 maps.",                "xp": 600,  "unlocked": false },
		{ "id": "legend_100",      "name": "Living Legend",     "desc": "Reach Level 100.",                    "xp": 2000, "unlocked": false },
	]
	var unlocked_count := achievements.filter(func(a): return a.unlocked).size()
	total_lbl.text = "Unlocked: %d / %d" % [unlocked_count, achievements.size()]

	for ach in achievements:
		list.add_child(_make_achievement_row(ach))


func _build_missions(category: String) -> void:
	total_lbl.text = category.capitalize() + " Missions"

	var missions_db := {
		"daily": [
			{ "name": "Win 1 Match",         "progress": 0, "goal": 1,   "reward": "150 Coins"   },
			{ "name": "Deal 2000 Damage",     "progress": 0, "goal": 2000,"reward": "100 Coins"   },
			{ "name": "Play 3 Matches",       "progress": 0, "goal": 3,   "reward": "200 Coins"   },
			{ "name": "Use Grapple 10 Times", "progress": 0, "goal": 10,  "reward": "75 Coins"    },
		],
		"weekly": [
			{ "name": "Win 10 Matches",       "progress": 0, "goal": 10,  "reward": "1 Battle Pass Tier" },
			{ "name": "Get 50 Kills",         "progress": 0, "goal": 50,  "reward": "500 Coins"          },
			{ "name": "Play All Game Modes",  "progress": 0, "goal": 8,   "reward": "200 Crystals"       },
		],
		"season": [
			{ "name": "Reach Gold Rank",      "progress": 0, "goal": 1,   "reward": "Exclusive Title"  },
			{ "name": "Win 50 Matches",       "progress": 0, "goal": 50,  "reward": "Season Avatar Frame" },
		],
	}

	var missions: Array = missions_db.get(category, [])
	for m in missions:
		list.add_child(_make_mission_row(m))


func _make_achievement_row(ach: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 64)

	var icon_rect := ColorRect.new()
	icon_rect.custom_minimum_size = Vector2(48, 48)
	icon_rect.color = Color(0.3, 0.7, 1.0, 0.8) if ach.unlocked else Color(0.3, 0.3, 0.4, 0.5)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var name_lbl := Label.new()
	name_lbl.text = ach.name
	if ach.unlocked:
		name_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.5))

	var desc_lbl := Label.new()
	desc_lbl.text = ach.desc
	desc_lbl.add_theme_font_size_override("font_size", 12)
	desc_lbl.add_theme_color_override("font_color", Color(0.65, 0.7, 0.8))

	info_vbox.add_child(name_lbl)
	info_vbox.add_child(desc_lbl)

	var xp_lbl := Label.new()
	xp_lbl.text = "+%d XP" % ach.xp
	xp_lbl.add_theme_color_override("font_color", Color(0.5, 1.0, 0.6))

	row.add_child(icon_rect)
	row.add_child(info_vbox)
	row.add_child(xp_lbl)
	return row


func _make_mission_row(m: Dictionary) -> VBoxContainer:
	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(0, 70)

	var header_row := HBoxContainer.new()
	var name_lbl := Label.new()
	name_lbl.text = m.name
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var reward_lbl := Label.new()
	reward_lbl.text = "🎁 " + m.reward
	reward_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))

	header_row.add_child(name_lbl)
	header_row.add_child(reward_lbl)

	var progress_bar := ProgressBar.new()
	progress_bar.max_value = m.goal
	progress_bar.value     = m.progress
	progress_bar.custom_minimum_size = Vector2(0, 14)

	var prog_lbl := Label.new()
	prog_lbl.text = "%d / %d" % [m.progress, m.goal]
	prog_lbl.add_theme_font_size_override("font_size", 11)
	prog_lbl.add_theme_color_override("font_color", Color(0.6, 0.7, 0.85))

	vbox.add_child(header_row)
	vbox.add_child(progress_bar)
	vbox.add_child(prog_lbl)
	return vbox
