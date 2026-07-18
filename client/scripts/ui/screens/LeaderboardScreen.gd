## LeaderboardScreen — Global & Friends Rankings
##
## Tabs:
##   Global        — top 100 players all-time
##   Season        — current season rankings
##   Friends       — your friends' standings
##   My Rank       — local player card

class_name LeaderboardScreen
extends Control

# ── Node References ────────────────────────────────────────────────────────────

@onready var tab_bar:    TabContainer  = $Panel/Tabs
@onready var rank_list:  VBoxContainer = $Panel/Tabs/CurrentTab/Scroll/List
@onready var my_rank_row:HBoxContainer = $Panel/MyRankStrip
@onready var back_btn:   AnimatedButton = $Panel/BackBtn
@onready var loading_lbl:Label         = $Panel/LoadingLabel

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	back_btn.pressed.connect(UIManager.pop)
	tab_bar.tab_changed.connect(_on_tab_changed)


func _setup(_data: Dictionary = {}) -> void:
	_fetch_leaderboard("global")


# ── Private ────────────────────────────────────────────────────────────────────

func _on_tab_changed(idx: int) -> void:
	var categories := ["global","season","friends"]
	if idx < categories.size():
		_fetch_leaderboard(categories[idx])
	else:
		_show_my_rank()


func _fetch_leaderboard(category: String) -> void:
	loading_lbl.visible = true
	loading_lbl.text    = "Loading…"
	for c in rank_list.get_children():
		c.queue_free()
	NetworkManager.send_ws("leaderboard", { "action": "get", "category": category })
	NetworkManager.message_received.connect(_on_ws_message, CONNECT_ONE_SHOT)


func _on_ws_message(channel: String, data: Dictionary) -> void:
	if channel != "leaderboard":
		return
	loading_lbl.visible = false
	var entries: Array = data.get("entries", [])
	_build_list(entries)
	_update_my_rank_strip(data.get("my_rank", 0), data.get("my_score", 0))


func _build_list(entries: Array) -> void:
	for i in range(entries.size()):
		var row := _make_rank_row(i + 1, entries[i])
		rank_list.add_child(row)


func _make_rank_row(position: int, entry: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 52)

	var is_me: bool = entry.get("player_id","") == PlayerData.player_id

	## Highlight own row
	if is_me:
		var bg := PanelContainer.new()
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.2, 0.4, 0.7, 0.3)
		s.corner_radius_top_left = 6; s.corner_radius_top_right = 6
		s.corner_radius_bottom_left = 6; s.corner_radius_bottom_right = 6
		bg.add_theme_stylebox_override("panel", s)
		bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(bg)

	var rank_lbl := Label.new()
	rank_lbl.text = _rank_medal(position)
	rank_lbl.custom_minimum_size = Vector2(48, 0)
	rank_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rank_lbl.add_theme_font_size_override("font_size", 18)

	var name_lbl := Label.new()
	name_lbl.text = entry.get("name","Guardian")
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if is_me:
		name_lbl.add_theme_color_override("font_color", Color(0.4, 0.85, 1.0))

	var score_lbl := Label.new()
	score_lbl.text = _fmt_score(entry.get("score", 0))
	score_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	score_lbl.custom_minimum_size = Vector2(80, 0)
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var level_lbl := Label.new()
	level_lbl.text = "Lv.%d" % entry.get("level", 1)
	level_lbl.add_theme_color_override("font_color", Color(0.6, 0.7, 0.85))
	level_lbl.custom_minimum_size = Vector2(50, 0)

	row.add_child(rank_lbl)
	row.add_child(name_lbl)
	row.add_child(level_lbl)
	row.add_child(score_lbl)
	return row


func _update_my_rank_strip(position: int, score: int) -> void:
	for c in my_rank_row.get_children():
		c.queue_free()
	var lbl := Label.new()
	lbl.text = "Your rank: #%d  •  Score: %s" % [position, _fmt_score(score)]
	lbl.add_theme_color_override("font_color", Color(0.4, 0.85, 1.0))
	my_rank_row.add_child(lbl)


func _show_my_rank() -> void:
	loading_lbl.visible = false
	for c in rank_list.get_children():
		c.queue_free()
	var info_lbl := Label.new()
	info_lbl.text = "Your detailed season stats are available here."
	info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rank_list.add_child(info_lbl)


func _rank_medal(pos: int) -> String:
	match pos:
		1: return "🥇"
		2: return "🥈"
		3: return "🥉"
		_: return "#%d" % pos


func _fmt_score(n: int) -> String:
	if n >= 1_000_000:
		return "%.1fM" % (float(n) / 1_000_000.0)
	elif n >= 1_000:
		return "%.1fK" % (float(n) / 1_000.0)
	return str(n)
