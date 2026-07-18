## LobbyPresenceManager — Real-time Online Player Sync
##
## Autoload singleton. Tracks which players are online in the lobby,
## their positions, emotes, and avatars.
## Communicates with the server via WebSocket presence channel.
##
## Usage:
##   LobbyPresenceManager.get_online_players() → Array[Dictionary]
##   LobbyPresenceManager.update_position(pos) → broadcasts local position

extends Node

# ── Signals ────────────────────────────────────────────────────────────────────

signal player_entered_lobby(player_data: Dictionary)
signal player_left_lobby(player_id: String)
signal player_moved(player_id: String, position: Vector2)
signal player_emoted(player_id: String, emote_id: String)
signal friend_request_received(from_id: String, from_name: String)
signal friend_request_resolved(player_id: String, accepted: bool)
signal party_invite_received(from_id: String, party_id: String)
signal online_count_changed(count: int)

# ── Constants ──────────────────────────────────────────────────────────────────

const POSITION_BROADCAST_RATE: float = 0.1   ## 10 Hz lobby position updates
const PRESENCE_HEARTBEAT:      float = 30.0  ## Re-announce presence

# ── State ──────────────────────────────────────────────────────────────────────

var _online_players:  Dictionary = {}   ## player_id → { name, pos, avatar, status }
var _friends:         Array[Dictionary] = []   ## { id, name, status, level }
var _pending_requests:Array[Dictionary] = []   ## incoming friend requests

var _pos_timer:       float = 0.0
var _heartbeat_timer: float = 0.0

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	NetworkManager.message_received.connect(_on_ws_message)


func _process(delta: float) -> void:
	_pos_timer       += delta
	_heartbeat_timer += delta

	if _pos_timer >= POSITION_BROADCAST_RATE:
		_pos_timer = 0.0
		_broadcast_position()

	if _heartbeat_timer >= PRESENCE_HEARTBEAT:
		_heartbeat_timer = 0.0
		_send_presence_heartbeat()


# ── Public API ─────────────────────────────────────────────────────────────────

## Announce local player has entered the lobby.
func enter_lobby() -> void:
	if not PlayerData.is_loaded():
		return
	NetworkManager.send_ws("presence", {
		"action":    "enter",
		"name":      PlayerData.display_name,
		"level":     PlayerData.level,
		"avatar":    PlayerData.avatar_url,
		"title":     PlayerData.title,
	})


## Announce local player is leaving the lobby.
func leave_lobby() -> void:
	NetworkManager.send_ws("presence", { "action": "leave" })
	_online_players.clear()


## Broadcast local player's world position.
func update_position(pos: Vector2) -> void:
	_pending_pos = pos


## Play an emote and broadcast it.
func broadcast_emote(emote_id: String) -> void:
	NetworkManager.send_ws("presence", {
		"action":   "emote",
		"emote_id": emote_id,
	})


## Get all currently online players (read-only copy).
func get_online_players() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for pid in _online_players:
		result.append(_online_players[pid].duplicate())
	return result


## Get friend list.
func get_friends() -> Array[Dictionary]:
	return _friends.duplicate()


## Get pending friend requests.
func get_pending_requests() -> Array[Dictionary]:
	return _pending_requests.duplicate()


## Send a friend request.
func send_friend_request(target_id: String) -> void:
	NetworkManager.send_ws("social", {
		"action":    "friend_request",
		"target_id": target_id,
	})


## Respond to a friend request.
func respond_friend_request(from_id: String, accept: bool) -> void:
	NetworkManager.send_ws("social", {
		"action":    "friend_response",
		"from_id":   from_id,
		"accepted":  accept,
	})
	_pending_requests = _pending_requests.filter(func(r): return r.id != from_id)


## Invite a friend to your party.
func invite_to_party(target_id: String) -> void:
	if RoomManager.current_room.is_empty():
		UIManager.show_toast("Create or join a room first.")
		return
	NetworkManager.send_ws("social", {
		"action":    "party_invite",
		"target_id": target_id,
		"room_code": RoomManager.room_code,
	})


## Accept a party invitation.
func accept_party_invite(from_id: String, room_code: String) -> void:
	RoomManager.join_room(room_code)
	NetworkManager.send_ws("social", {
		"action":    "party_accept",
		"from_id":   from_id,
	})


# ── WebSocket Router ───────────────────────────────────────────────────────────

func _on_ws_message(channel: String, data: Dictionary) -> void:
	match channel:
		"presence":
			_handle_presence(data)
		"social":
			_handle_social(data)
		"friends":
			_handle_friends_list(data)


func _handle_presence(data: Dictionary) -> void:
	var action: String    = data.get("action", "")
	var pid:    String    = data.get("player_id", "")

	match action:
		"enter":
			var info: Dictionary = {
				"id":     pid,
				"name":   data.get("name",   "Guardian"),
				"level":  data.get("level",  1),
				"avatar": data.get("avatar", ""),
				"title":  data.get("title",  ""),
				"pos":    Vector2.ZERO,
			}
			_online_players[pid] = info
			player_entered_lobby.emit(info)
			online_count_changed.emit(_online_players.size())

		"leave":
			_online_players.erase(pid)
			player_left_lobby.emit(pid)
			online_count_changed.emit(_online_players.size())

		"move":
			if _online_players.has(pid):
				var x: float = data.get("x", 0.0)
				var y: float = data.get("y", 0.0)
				_online_players[pid].pos = Vector2(x, y)
				player_moved.emit(pid, Vector2(x, y))

		"emote":
			player_emoted.emit(pid, data.get("emote_id", "wave"))

		"snapshot":
			## Full online list on connect
			for player in data.get("players", []):
				var player_id: String = player.get("id", "")
				_online_players[player_id] = player
				player_entered_lobby.emit(player)
			online_count_changed.emit(_online_players.size())


func _handle_social(data: Dictionary) -> void:
	var action: String = data.get("action", "")
	match action:
		"friend_request":
			var req: Dictionary = {
				"id":   data.get("from_id",   ""),
				"name": data.get("from_name", "Guardian"),
			}
			_pending_requests.append(req)
			friend_request_received.emit(req.id, req.name)

		"friend_response":
			var accepted: bool = data.get("accepted", false)
			friend_request_resolved.emit(data.get("to_id", ""), accepted)
			if accepted:
				_friends.append({
					"id":     data.get("to_id", ""),
					"name":   data.get("to_name", ""),
					"status": "online",
					"level":  data.get("level", 1),
				})

		"party_invite":
			party_invite_received.emit(data.get("from_id", ""), data.get("room_code", ""))

		"friend_online":
			for f in _friends:
				if f.id == data.get("friend_id", ""):
					f.status = "online"


func _handle_friends_list(data: Dictionary) -> void:
	_friends = data.get("friends", [])


func _broadcast_position() -> void:
	if not PlayerData.is_loaded():
		return
	NetworkManager.send_ws("presence", {
		"action": "move",
		"x":      _pending_pos.x,
		"y":      _pending_pos.y,
	})


func _send_presence_heartbeat() -> void:
	if PlayerData.is_loaded():
		enter_lobby()


var _pending_pos: Vector2 = Vector2.ZERO
