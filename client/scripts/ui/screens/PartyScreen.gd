## PartyScreen — Pre-Match Party & Room Lobby
##
## Shows:
##   - Current room info (mode, map, code)
##   - Party member slots
##   - Ready toggle
##   - Chat within the party
##   - Leave party button
##
## Integrates directly with RoomManager signals.

class_name PartyScreen
extends Control

# ── Node References ────────────────────────────────────────────────────────────

@onready var room_code_lbl:  Label          = $Panel/Header/RoomCodeLabel
@onready var mode_lbl:       Label          = $Panel/Header/ModeLabel
@onready var map_lbl:        Label          = $Panel/Header/MapLabel
@onready var members_list:   VBoxContainer  = $Panel/MembersList
@onready var ready_btn:      AnimatedButton = $Panel/BottomRow/ReadyBtn
@onready var leave_btn:      AnimatedButton = $Panel/BottomRow/LeaveBtn
@onready var start_btn:      AnimatedButton = $Panel/BottomRow/StartBtn
@onready var party_chat:     VBoxContainer  = $Panel/ChatArea/Scroll/Messages
@onready var chat_edit:      LineEdit       = $Panel/ChatArea/InputRow/Edit
@onready var chat_send_btn:  AnimatedButton = $Panel/ChatArea/InputRow/SendBtn
@onready var back_btn:       AnimatedButton = $Panel/BackBtn

# ── State ──────────────────────────────────────────────────────────────────────

var _is_ready: bool = false

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	back_btn.pressed.connect(UIManager.pop)
	leave_btn.pressed.connect(_on_leave)
	ready_btn.pressed.connect(_on_toggle_ready)
	start_btn.pressed.connect(_on_start)
	chat_send_btn.pressed.connect(_on_chat_send)
	chat_edit.text_submitted.connect(func(_t): _on_chat_send())

	leave_btn.accent_color = Color(1.0, 0.35, 0.35)

	RoomManager.room_state_changed.connect(_refresh)
	RoomManager.member_joined.connect(_refresh)
	RoomManager.member_left.connect(_refresh)
	RoomManager.member_ready_changed.connect(_refresh)
	NetworkManager.message_received.connect(_on_ws)


func _setup(_data: Dictionary = {}) -> void:
	_refresh()


# ── Private ────────────────────────────────────────────────────────────────────

func _refresh(_ignored = null) -> void:
	var room: Dictionary = RoomManager.current_room
	if room.is_empty():
		room_code_lbl.text = "No Room"
		return

	room_code_lbl.text = "Code: %s" % RoomManager.room_code
	mode_lbl.text      = "Mode: %s" % room.get("mode","?")
	map_lbl.text       = "Map: %s"  % room.get("map","?")

	_build_members_list(room.get("members",[]))

	var is_host: bool = room.get("host_id","") == PlayerData.player_id
	start_btn.visible = is_host
	var all_ready: bool = room.get("members",[]).all(func(m): return m.get("ready",false))
	start_btn.disabled = not all_ready


func _build_members_list(members: Array) -> void:
	for c in members_list.get_children():
		c.queue_free()
	for i in range(4):
		if i < members.size():
			members_list.add_child(_make_member_row(members[i]))
		else:
			members_list.add_child(_make_empty_slot(i + 1))


func _make_member_row(member: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 56)

	var ready_dot := ColorRect.new()
	ready_dot.custom_minimum_size = Vector2(12, 12)
	ready_dot.color = Color(0.2, 1.0, 0.4) if member.get("ready",false) else Color(0.8, 0.35, 0.3)

	var name_lbl := Label.new()
	name_lbl.text = "%s  Lv.%d" % [member.get("name","Guardian"), member.get("level",1)]
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if member.get("id","") == PlayerData.player_id:
		name_lbl.add_theme_color_override("font_color", Color(0.4, 0.85, 1.0))

	var host_badge := Label.new()
	host_badge.text = "HOST"
	host_badge.visible = member.get("is_host", false)
	host_badge.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	host_badge.add_theme_font_size_override("font_size", 11)

	row.add_child(ready_dot)
	row.add_child(name_lbl)
	row.add_child(host_badge)
	return row


func _make_empty_slot(slot_num: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 56)
	var lbl := Label.new()
	lbl.text = "— Slot %d (Waiting…)" % slot_num
	lbl.add_theme_color_override("font_color", Color(0.4, 0.45, 0.6))
	row.add_child(lbl)
	return row


func _on_toggle_ready() -> void:
	_is_ready = not _is_ready
	RoomManager.set_ready(_is_ready)
	ready_btn.text          = "Cancel Ready" if _is_ready else "Ready!"
	ready_btn.accent_color  = Color(1.0, 0.5, 0.2) if _is_ready else Color(0.2, 0.9, 0.4)


func _on_start() -> void:
	RoomManager.start_match()


func _on_leave() -> void:
	RoomManager.leave_room()
	UIManager.pop()


func _on_chat_send() -> void:
	var text: String = chat_edit.text.strip_edges()
	if text.is_empty():
		return
	NetworkManager.send_ws("room_chat", {
		"action": "send",
		"room_code": RoomManager.room_code,
		"message": text,
	})
	_add_chat_message(PlayerData.display_name, text, true)
	chat_edit.text = ""
	chat_edit.grab_focus()


func _on_ws(channel: String, data: Dictionary) -> void:
	if channel != "room_chat":
		return
	_add_chat_message(data.get("sender_name","?"), data.get("message",""), false)


func _add_chat_message(sender: String, text: String, is_local: bool) -> void:
	var row := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = "[%s] %s" % [sender, text]
	lbl.add_theme_font_size_override("font_size", 13)
	if is_local:
		lbl.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0))
	row.add_child(lbl)
	party_chat.add_child(row)
	## Scroll to bottom
	await get_tree().process_frame
	var scroll := party_chat.get_parent() as ScrollContainer
	if scroll:
		scroll.scroll_vertical = scroll.get_v_scroll_bar().max_value
