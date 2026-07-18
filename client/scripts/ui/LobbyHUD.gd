## LobbyHUD — Always-Visible Lobby Overlay
##
## Persistent HUD over the lobby world showing:
##   - Currency bar (Coins + Crystals)
##   - Online player count
##   - Notification bell
##   - Quick action bar (Settings, Profile, Friends, Chat)
##   - Party status strip
##   - Incoming notification toasts
##
## Bound to LobbyPlayer via bind_lobby_player() by LobbyWorld.

class_name LobbyHUD
extends CanvasLayer

# ── Constants ──────────────────────────────────────────────────────────────────

const CURRENCY_UPDATE_ANIM: float = 0.4
const NOTIF_TOAST_DURATION: float = 3.0

# ── Node References ────────────────────────────────────────────────────────────

@onready var coins_label:        Label  = $TopBar/CurrencyBox/CoinsBox/CoinsLabel
@onready var crystals_label:     Label  = $TopBar/CurrencyBox/CrystalBox/CrystalLabel
@onready var online_count_label: Label  = $TopBar/OnlineCount
@onready var player_name_label:  Label  = $TopBar/PlayerInfo/NameLabel
@onready var level_label:        Label  = $TopBar/PlayerInfo/LevelLabel
@onready var notif_btn:          Button = $TopBar/NotifBtn
@onready var notif_badge:        Label  = $TopBar/NotifBtn/Badge

@onready var quick_bar:          HBoxContainer  = $BottomBar/QuickBar
@onready var party_strip:        HBoxContainer  = $BottomBar/PartyStrip
@onready var party_label:        Label          = $BottomBar/PartyStrip/PartyLabel

@onready var notif_stack:        VBoxContainer  = $NotifStack

# ── State ──────────────────────────────────────────────────────────────────────

var _lobby_player:     LobbyPlayer = null
var _notif_count:      int         = 0
var _displayed_coins:  int         = 0
var _displayed_xtal:   int         = 0

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	layer = 5  # Below UIManager (10) but above lobby world (0)
	_populate_player_info()
	_build_quick_bar()
	_connect_signals()
	_refresh_party_strip()


func _process(_delta: float) -> void:
	pass


# ── Public API ─────────────────────────────────────────────────────────────────

## Called by LobbyWorld once the local player is spawned.
func bind_lobby_player(player: LobbyPlayer) -> void:
	_lobby_player = player


## Display a brief notification toast in the HUD.
func push_notification(message: String, icon_id: String = "") -> void:
	_notif_count += 1
	_notif_badge_refresh()

	var notif := _make_notif_label(message)
	notif_stack.add_child(notif)

	if not SettingsManager.reduce_motion:
		notif.modulate.a = 0.0
		var t := create_tween()
		t.tween_property(notif, "modulate:a", 1.0, 0.2)
		t.tween_interval(NOTIF_TOAST_DURATION)
		t.tween_property(notif, "modulate:a", 0.0, 0.3)
		t.tween_callback(notif.queue_free)
	else:
		await get_tree().create_timer(NOTIF_TOAST_DURATION).timeout
		notif.queue_free()


# ── Private ────────────────────────────────────────────────────────────────────

func _populate_player_info() -> void:
	if not PlayerData.is_loaded():
		return
	player_name_label.text = PlayerData.display_name
	level_label.text       = "Lv. %d" % PlayerData.level
	_displayed_coins = PlayerData.coins
	_displayed_xtal  = PlayerData.crystals
	coins_label.text    = _fmt_number(PlayerData.coins)
	crystals_label.text = _fmt_number(PlayerData.crystals)


func _build_quick_bar() -> void:
	var actions := [
		{ "id": "profile",     "label": "👤", "screen": "profile"     },
		{ "id": "friends",     "label": "👥", "screen": "friends"     },
		{ "id": "global_chat", "label": "💬", "screen": "global_chat" },
		{ "id": "settings",    "label": "⚙",  "screen": "settings"    },
	]
	for act in actions:
		var btn := AnimatedButton.new()
		btn.text = act.label
		btn.tooltip_text = act.id.capitalize().replace("_", " ")
		btn.custom_minimum_size = Vector2(44, 44)
		btn.pressed.connect(UIManager.push.bind(act.screen))
		quick_bar.add_child(btn)


func _connect_signals() -> void:
	EventBus.coins_gained.connect(_on_coins_gained)
	EventBus.crystals_gained.connect(_on_crystals_gained)
	LobbyPresenceManager.online_count_changed.connect(_on_online_count)
	LobbyPresenceManager.friend_request_received.connect(_on_friend_request)
	LobbyPresenceManager.party_invite_received.connect(_on_party_invite)
	RoomManager.room_joined.connect(_on_room_joined)
	RoomManager.room_left.connect(_on_room_left)


func _refresh_party_strip() -> void:
	var in_room: bool = not RoomManager.current_room.is_empty()
	party_strip.visible = in_room
	if in_room:
		party_label.text = "Party: %s" % RoomManager.room_code


func _notif_badge_refresh() -> void:
	notif_badge.visible = _notif_count > 0
	notif_badge.text    = str(min(_notif_count, 9)) + ("+" if _notif_count > 9 else "")


func _make_notif_label(text: String) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.10, 0.20, 0.88)
	style.corner_radius_top_left     = 8
	style.corner_radius_top_right    = 8
	style.corner_radius_bottom_left  = 8
	style.corner_radius_bottom_right = 8
	panel.add_theme_stylebox_override("panel", style)

	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	lbl.add_theme_font_size_override("font_size", 14)
	panel.add_child(lbl)
	return panel


func _fmt_number(n: int) -> String:
	if n >= 1_000_000:
		return "%.1fM" % (float(n) / 1_000_000.0)
	elif n >= 1_000:
		return "%.1fK" % (float(n) / 1_000.0)
	return str(n)


# ── Event Handlers ─────────────────────────────────────────────────────────────

func _on_coins_gained(_player_id: int, amount: int) -> void:
	PlayerData.coins += amount
	_animate_currency(coins_label, PlayerData.coins)


func _on_crystals_gained(_player_id: int, amount: int) -> void:
	PlayerData.crystals += amount
	_animate_currency(crystals_label, PlayerData.crystals)


func _animate_currency(label: Label, target: int) -> void:
	if SettingsManager.reduce_motion:
		label.text = _fmt_number(target)
		return
	var from: int = int(label.text.replace("K","000").replace("M","000000"))
	var tween := create_tween()
	tween.tween_method(func(v: int): label.text = _fmt_number(v), from, target, CURRENCY_UPDATE_ANIM)


func _on_online_count(count: int) -> void:
	online_count_label.text = "🌐 %d online" % count


func _on_friend_request(from_id: String, from_name: String) -> void:
	push_notification("Friend request from %s" % from_name)
	_notif_count += 1
	_notif_badge_refresh()


func _on_party_invite(from_id: String, _room_code: String) -> void:
	push_notification("Party invite from player %s" % from_id)


func _on_room_joined(_room_data: Dictionary) -> void:
	_refresh_party_strip()


func _on_room_left() -> void:
	_refresh_party_strip()
