## FriendsScreen — Friends, Requests & Social Hub
##
## Tabs:
##   Online Friends — list with invite / message
##   All Friends    — full list with unfriend
##   Requests       — pending incoming/outgoing
##   Find Players   — search by display name

class_name FriendsScreen
extends Control

# ── Node References ────────────────────────────────────────────────────────────

@onready var tab_bar:          TabContainer    = $Panel/Tabs
@onready var online_list:      VBoxContainer   = $Panel/Tabs/Online/Scroll/List
@onready var all_list:         VBoxContainer   = $Panel/Tabs/AllFriends/Scroll/List
@onready var req_list:         VBoxContainer   = $Panel/Tabs/Requests/Scroll/List
@onready var search_edit:      LineEdit        = $Panel/Tabs/Find/SearchBar/Edit
@onready var search_btn:       AnimatedButton  = $Panel/Tabs/Find/SearchBar/Btn
@onready var search_results:   VBoxContainer   = $Panel/Tabs/Find/Scroll/Results
@onready var back_btn:         AnimatedButton  = $Panel/BackBtn
@onready var online_badge:     Label           = $Panel/Tabs/Online/BadgeLabel

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	back_btn.pressed.connect(UIManager.pop)
	search_btn.pressed.connect(_on_search)
	LobbyPresenceManager.friend_request_received.connect(_refresh_requests)
	LobbyPresenceManager.friend_request_resolved.connect(_refresh_all)


func _setup(_data: Dictionary = {}) -> void:
	_refresh_all("")


# ── Private ────────────────────────────────────────────────────────────────────

func _refresh_all(_ignored = null) -> void:
	_build_friends_list()
	_build_requests_list()


func _build_friends_list() -> void:
	for c in online_list.get_children():  c.queue_free()
	for c in all_list.get_children():     c.queue_free()

	var friends := LobbyPresenceManager.get_friends()
	var online_friends := friends.filter(func(f): return f.get("status","") == "online")
	online_badge.text = str(online_friends.size())

	for f in online_friends:
		online_list.add_child(_make_friend_row(f, true))
	for f in friends:
		all_list.add_child(_make_friend_row(f, false))


func _build_requests_list() -> void:
	for c in req_list.get_children():
		c.queue_free()
	for req in LobbyPresenceManager.get_pending_requests():
		req_list.add_child(_make_request_row(req))


func _make_friend_row(f: Dictionary, online: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 50)

	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(10, 10)
	dot.color = Color(0.2, 1.0, 0.4) if online else Color(0.5, 0.5, 0.5)

	var name_lbl := Label.new()
	name_lbl.text = "%s  Lv.%d" % [f.get("name","Guardian"), f.get("level",1)]
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var invite_btn := AnimatedButton.new()
	invite_btn.text = "Party"
	invite_btn.visible = online
	invite_btn.pressed.connect(func(): LobbyPresenceManager.invite_to_party(f.get("id","")))

	var msg_btn := AnimatedButton.new()
	msg_btn.text = "Chat"
	msg_btn.pressed.connect(func(): UIManager.push("global_chat", { "dm_target": f.id }))

	row.add_child(dot)
	row.add_child(name_lbl)
	row.add_child(invite_btn)
	row.add_child(msg_btn)
	return row


func _make_request_row(req: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = "%s wants to be friends" % req.get("name", "Guardian")
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var accept_btn := AnimatedButton.new()
	accept_btn.text = "✓"
	accept_btn.accent_color = Color(0.2, 0.9, 0.4)
	accept_btn.pressed.connect(func(): LobbyPresenceManager.respond_friend_request(req.get("id",""), true))

	var decline_btn := AnimatedButton.new()
	decline_btn.text = "✗"
	decline_btn.accent_color = Color(1.0, 0.35, 0.35)
	decline_btn.pressed.connect(func(): LobbyPresenceManager.respond_friend_request(req.get("id",""), false))

	row.add_child(lbl)
	row.add_child(accept_btn)
	row.add_child(decline_btn)
	return row


func _on_search() -> void:
	var query: String = search_edit.text.strip_edges()
	if query.is_empty():
		return
	for c in search_results.get_children():
		c.queue_free()
	NetworkManager.send_ws("social", { "action": "search", "query": query })


func _refresh_requests(_a = null, _b = null) -> void:
	_build_requests_list()
