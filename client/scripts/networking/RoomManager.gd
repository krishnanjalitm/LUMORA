## RoomManager — Create, Join, and Leave Multiplayer Rooms via Room Codes
##
## Autoload singleton on the client side.
## Bridges the WebSocket lobby API (Node.js backend) with the ENet game session.
##
## Flow:
##   1. Host calls create_room()  → WS sends lobby:create → server responds with room code
##   2. Guest calls join_room(code) → WS sends lobby:join → server confirms
##   3. When all players ready:  server sends game:session_info
##   4. RoomManager receives session_info → tells NetworkSyncManager to connect ENet
##
## Room codes: 6 uppercase alphanumeric chars (generated server-side in lobbyService.js)
##
## Add to autoloads in project.godot:
##   RoomManager="*res://scripts/networking/RoomManager.gd"

extends Node

# ── Signals ────────────────────────────────────────────────────────────────────

signal room_created(code: String, room: Dictionary)
signal room_joined(room: Dictionary)
signal room_updated(room: Dictionary)
signal room_left
signal room_error(message: String)
signal match_starting(config: Dictionary)
signal player_ready_changed(player_id: String, is_ready: bool)
## Phase 5 — Lobby browser & party screen signals
signal room_list_updated(rooms: Array)
signal room_state_changed(room: Dictionary)
signal member_joined(room: Dictionary)
signal member_left(room: Dictionary)
signal member_ready_changed(room: Dictionary)

# ── Constants ──────────────────────────────────────────────────────────────────

const MAX_PLAYERS: int = 8
const MIN_PLAYERS: int = 2

# ── State ──────────────────────────────────────────────────────────────────────

var current_room:   Dictionary = {}
var room_code:      String     = ""
var is_host:        bool       = false
var local_ready:    bool       = false

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	NetworkManager.message_received.connect(_on_ws_message)


# ── Public API ─────────────────────────────────────────────────────────────────

## Create a new room.
## Accepts either create_room("FFA") or create_room({"mode":"FFA","map":"Sky Temple","private":false})
func create_room(config = "FREE_FOR_ALL", is_private: bool = false) -> void:
	if not _check_connected():
		return
	var mode_str: String
	var map_str:  String  = ""
	var priv:     bool    = is_private
	if config is Dictionary:
		mode_str = config.get("mode",    "FFA")
		map_str  = config.get("map",     "")
		priv     = config.get("private", false)
	else:
		mode_str = str(config)
	NetworkManager.send_ws("lobby", {
		"action":    "create",
		"mode":      mode_str,
		"map":       map_str,
		"isPrivate": priv,
	})


## Fetch the public room list for the browser screen.
func fetch_room_list() -> void:
	list_public_rooms()


## Start the match (host only).
func start_match() -> void:
	if current_room.is_empty() or not is_host:
		return
	NetworkManager.send_ws("lobby", {
		"action":  "start",
		"lobbyId": current_room.get("id", ""),
	})


## Join a room by code (4–8 characters accepted for flexibility).
func join_room(code: String) -> void:
	if not _check_connected():
		return
	if code.length() < 4:
		room_error.emit("Invalid room code.")
		return
	NetworkManager.send_ws("lobby", {
		"action": "join",
		"code":   code.to_upper().strip_edges(),
	})


## Leave the current room.
func leave_room() -> void:
	if current_room.is_empty():
		return
	NetworkManager.send_ws("lobby", {
		"action":  "leave",
		"lobbyId": current_room.get("id", ""),
	})
	_clear_room()
	room_left.emit()


## Toggle ready state for the local player.
func set_ready(ready: bool) -> void:
	if current_room.is_empty():
		return
	local_ready = ready
	NetworkManager.send_ws("lobby", {
		"action":  "ready",
		"lobbyId": current_room.get("id", ""),
		"isReady": ready,
	})


## List public rooms (for browse screen).
func list_public_rooms() -> void:
	NetworkManager.send_ws("lobby", { "action": "list" })


## Send a quick-chat in the current lobby.
func send_quick_chat(key: String) -> void:
	if current_room.is_empty():
		return
	NetworkManager.send_ws("lobby", {
		"action":  "quick_chat",
		"lobbyId": current_room.get("id", ""),
		"key":     key,
	})


# ── WS Message Routing ─────────────────────────────────────────────────────────

func _on_ws_message(channel: String, data: Dictionary) -> void:
	if channel != "lobby" and channel != "match":
		return

	var action: String = data.get("action", data.get("type", ""))

	match action:
		"created":
			_handle_created(data)
		"joined":
			_handle_joined(data)
		"state":
			_handle_state(data)
		"error":
			room_error.emit(data.get("message", "Unknown error."))
		"left":
			_clear_room()
			room_left.emit()
		"starting":
			_handle_match_starting(data)
		"list":
			var rooms: Array = data.get("rooms", [])
			room_list_updated.emit(rooms)


# ── Message Handlers ─────────────────────────────────────────────────────────

func _handle_created(data: Dictionary) -> void:
	var lobby: Dictionary = data.get("lobby", {})
	current_room = lobby
	room_code    = lobby.get("code", "")
	is_host      = true
	room_created.emit(room_code, current_room)

	if OS.is_debug_build():
		print("[RoomManager] Created room: %s" % room_code)


func _handle_joined(data: Dictionary) -> void:
	var lobby: Dictionary = data.get("lobby", {})
	current_room = lobby
	room_code    = lobby.get("code", "")
	is_host      = false
	room_joined.emit(current_room)

	if OS.is_debug_build():
		print("[RoomManager] Joined room: %s" % room_code)


func _handle_state(data: Dictionary) -> void:
	current_room = data.get("lobby", data)
	room_updated.emit(current_room)
	room_state_changed.emit(current_room)
	member_ready_changed.emit(current_room)

	# Check ready change
	for p in current_room.get("players", []):
		player_ready_changed.emit(p.get("id", ""), p.get("isReady", false))


func _handle_match_starting(data: Dictionary) -> void:
	var config: Dictionary = {
		"mode":         data.get("mode",    "FREE_FOR_ALL"),
		"map_id":       data.get("map_id",  0),
		"lobby_id":     data.get("lobbyId", ""),
		"players":      data.get("players", []),
		"duration":     data.get("duration", 600.0),
	}
	match_starting.emit(config)

	if OS.is_debug_build():
		print("[RoomManager] Match starting: %s" % str(config))


# ── Helpers ────────────────────────────────────────────────────────────────────

func _clear_room() -> void:
	current_room = {}
	room_code    = ""
	is_host      = false
	local_ready  = false


func _check_connected() -> bool:
	if NetworkManager.status != NetworkManager.ConnectionStatus.CONNECTED:
		room_error.emit("Not connected to server.")
		return false
	return true
