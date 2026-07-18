## GlobalChatScreen — World Chat & Direct Messages
##
## Channels:
##   Global  — public world chat (rate-limited)
##   Region  — players in same server region
##   DM      — direct messages to a friend
##
## Opens a DM automatically when pushed with data = { "dm_target": player_id }

class_name GlobalChatScreen
extends Control

# ── Constants ──────────────────────────────────────────────────────────────────

const MAX_MESSAGES:   int   = 100
const SEND_COOLDOWN:  float = 0.8   ## Anti-spam in seconds

# ── Node References ────────────────────────────────────────────────────────────

@onready var tab_bar:       TabContainer  = $Panel/Tabs
@onready var message_list:  VBoxContainer = $Panel/Tabs/CurrentTab/Scroll/Messages
@onready var chat_input:    LineEdit      = $Panel/InputRow/ChatInput
@onready var send_btn:      AnimatedButton = $Panel/InputRow/SendBtn
@onready var back_btn:      AnimatedButton = $Panel/BackBtn
@onready var online_count:  Label         = $Panel/Header/OnlineCount
@onready var emoji_btn:     Button        = $Panel/InputRow/EmojiBtn
@onready var emoji_panel:   GridContainer = $EmojiPanel

# ── State ──────────────────────────────────────────────────────────────────────

var _active_channel:   String = "global"
var _send_cooldown_t:  float  = 0.0
var _emoji_visible:    bool   = false

const EMOJIS: Array[String] = ["😊","😂","🔥","💎","⚡","🌟","🎮","👑","💪","🎉","❤️","👍","😎","🤔","😮"]

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	back_btn.pressed.connect(UIManager.pop)
	send_btn.pressed.connect(_send_message)
	chat_input.text_submitted.connect(func(_t): _send_message())
	emoji_btn.pressed.connect(_toggle_emoji_panel)
	tab_bar.tab_changed.connect(_on_tab_changed)
	emoji_panel.visible = false

	_build_emoji_panel()
	_connect_ws()
	online_count.text = "🌐 %d online" % LobbyPresenceManager._online_players.size()


func _setup(data: Dictionary = {}) -> void:
	var dm_target: String = data.get("dm_target","")
	if not dm_target.is_empty():
		tab_bar.current_tab = 2  # DM tab
		_active_channel = "dm:" + dm_target
	_load_channel_history(_active_channel)


func _process(delta: float) -> void:
	if _send_cooldown_t > 0.0:
		_send_cooldown_t -= delta
		send_btn.disabled = _send_cooldown_t > 0.0


# ── Private ────────────────────────────────────────────────────────────────────

func _build_emoji_panel() -> void:
	emoji_panel.columns = 5
	for emoji in EMOJIS:
		var btn := Button.new()
		btn.text = emoji
		btn.custom_minimum_size = Vector2(36, 36)
		btn.pressed.connect(func(): _insert_emoji(emoji))
		emoji_panel.add_child(btn)


func _on_tab_changed(idx: int) -> void:
	match idx:
		0: _active_channel = "global"
		1: _active_channel = "region"
		2: _active_channel = "dm"
	_load_channel_history(_active_channel)


func _load_channel_history(channel: String) -> void:
	for c in message_list.get_children():
		c.queue_free()
	NetworkManager.send_ws("chat", {
		"action":  "get_history",
		"channel": channel,
		"limit":   50,
	})


func _send_message() -> void:
	if _send_cooldown_t > 0.0:
		return
	var text: String = chat_input.text.strip_edges()
	if text.is_empty() or text.length() > 200:
		return

	_send_cooldown_t = SEND_COOLDOWN
	NetworkManager.send_ws("chat", {
		"action":   "send",
		"channel":  _active_channel,
		"message":  text,
	})
	_add_message(PlayerData.display_name, text, true)
	chat_input.text = ""
	chat_input.grab_focus()


func _connect_ws() -> void:
	NetworkManager.message_received.connect(_on_ws)


func _on_ws(channel: String, data: Dictionary) -> void:
	match channel:
		"chat":
			var action: String = data.get("action","")
			if action == "message":
				_add_message(data.get("sender_name","?"), data.get("message",""), false)
			elif action == "history":
				for msg in data.get("messages", []):
					_add_message(msg.get("sender_name","?"), msg.get("message",""), false)
		"presence":
			if data.get("action","") in ["enter","leave"]:
				online_count.text = "🌐 %d online" % LobbyPresenceManager._online_players.size()


func _add_message(sender: String, text: String, is_local: bool) -> void:
	if message_list.get_child_count() >= MAX_MESSAGES:
		message_list.get_child(0).queue_free()

	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 28)

	var sender_lbl := Label.new()
	sender_lbl.text = sender + ":"
	sender_lbl.add_theme_font_size_override("font_size", 13)
	sender_lbl.add_theme_color_override(
		"font_color",
		Color(0.5, 0.85, 1.0) if is_local else Color(0.8, 0.85, 1.0)
	)
	sender_lbl.custom_minimum_size = Vector2(120, 0)

	var msg_lbl := Label.new()
	msg_lbl.text = text
	msg_lbl.add_theme_font_size_override("font_size", 13)
	msg_lbl.add_theme_color_override("font_color", Color(0.9, 0.92, 1.0))
	msg_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD

	row.add_child(sender_lbl)
	row.add_child(msg_lbl)
	message_list.add_child(row)

	await get_tree().process_frame
	var scroll := message_list.get_parent() as ScrollContainer
	if scroll:
		scroll.scroll_vertical = scroll.get_v_scroll_bar().max_value


func _toggle_emoji_panel() -> void:
	_emoji_visible = not _emoji_visible
	emoji_panel.visible = _emoji_visible


func _insert_emoji(emoji: String) -> void:
	chat_input.text += emoji
	chat_input.grab_focus()
	_emoji_visible = false
	emoji_panel.visible = false
