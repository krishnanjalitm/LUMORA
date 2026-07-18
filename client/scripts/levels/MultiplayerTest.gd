## MultiplayerTest — Phase 4 Network Test Scene Controller
##
## Provides an in-game test harness for all Phase 4 multiplayer features:
##   1. Host a room (press H)
##   2. Join a room with a code (press J, enter code)
##   3. See remote players as PlayerReplica nodes
##   4. See your ping, reconciliation events, and room code live
##
## This is NOT a production scene — it exists for testing Phase 4.

extends Node2D

# ── Node References ────────────────────────────────────────────────────────────

@onready var camera:           LumoraCamera = $LumoraCamera
@onready var ping_label:       Label        = $HUDLayer/PingLabel
@onready var room_code_label:  Label        = $HUDLayer/RoomCodeLabel
@onready var player_count:     Label        = $HUDLayer/PlayerCountLabel
@onready var recon_debug:      Label        = $HUDLayer/ReconcileDebug
@onready var spawn_points:     Node2D       = $SpawnPoints

# ── State ──────────────────────────────────────────────────────────────────────

var _local_player:  PlayerController = null
var _ping_timer:    float = 0.0

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	GameManager.change_state(GameManager.State.IN_GAME)

	RoomManager.room_created.connect(_on_room_created)
	RoomManager.room_joined.connect(_on_room_joined)
	RoomManager.room_updated.connect(_on_room_updated)
	RoomManager.match_starting.connect(_on_match_starting)
	RoomManager.room_error.connect(_on_room_error)

	EventBus.ping_updated.connect(_on_ping_updated)
	NetworkManager.peer_connected.connect(_on_peer_connected)
	NetworkManager.peer_disconnected.connect(_on_peer_disconnected)

	if OS.is_debug_build():
		print("[MultiplayerTest] Ready. Press H to host, J to join.")


func _process(delta: float) -> void:
	_ping_timer += delta
	if _ping_timer >= 2.0:
		_ping_timer = 0.0
		NetworkManager.request_ping()

	room_code_label.text  = "Room: %s" % (RoomManager.room_code if RoomManager.room_code else "------")
	player_count.text     = "Players: %d/8" % _count_players()
	ping_label.text       = "Ping: %dms" % NetworkSyncManager.get_ping()

	# Debug: show clock drift
	var drift: int = NetworkClock.tick - NetworkClock.server_tick
	recon_debug.text = "Tick: %d | Server: %d | Drift: %+d" % [
		NetworkClock.tick, NetworkClock.server_tick, drift
	]


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed():
		return

	match event.keycode:
		KEY_H:
			# Host a room
			RoomManager.create_room("FREE_FOR_ALL", false)
			print("[Test] Creating room...")

		KEY_J:
			# Join by code (prompt in debug)
			var code: String = _prompt_code()
			if code.length() == 6:
				RoomManager.join_room(code)
				print("[Test] Joining room: %s" % code)

		KEY_R:
			# Toggle ready
			RoomManager.set_ready(not RoomManager.local_ready)

		KEY_L:
			# Leave room
			RoomManager.leave_room()

		KEY_ESCAPE:
			RoomManager.leave_room()
			NetworkManager.disconnect_all()
			GameManager.change_state(GameManager.State.MAIN_MENU)


# ── Room Handlers ──────────────────────────────────────────────────────────────

func _on_room_created(code: String, _room: Dictionary) -> void:
	print("[MultiplayerTest] Room created: %s" % code)
	_try_spawn_local_player()


func _on_room_joined(room: Dictionary) -> void:
	print("[MultiplayerTest] Joined room: %s" % room.get("code", "?"))
	_try_spawn_local_player()


func _on_room_updated(room: Dictionary) -> void:
	player_count.text = "Players: %d/8" % room.get("players", []).size()


func _on_match_starting(_config: Dictionary) -> void:
	print("[MultiplayerTest] Match starting!")


func _on_room_error(msg: String) -> void:
	push_warning("[MultiplayerTest] Room error: %s" % msg)


func _on_ping_updated(ping_ms: int) -> void:
	ping_label.text = "Ping: %dms" % ping_ms


func _on_peer_connected(id: int) -> void:
	print("[MultiplayerTest] Peer connected: %d" % id)
	_update_player_count()


func _on_peer_disconnected(id: int) -> void:
	print("[MultiplayerTest] Peer disconnected: %d" % id)
	_update_player_count()


# ── Spawn ──────────────────────────────────────────────────────────────────────

func _try_spawn_local_player() -> void:
	if _local_player != null:
		return
	var spawn_pos: Vector2 = _get_spawn_point(0)
	var peer_id:   int     = NetworkManager.local_peer_id
	_local_player = NetworkedSpawner.spawn_player(peer_id, spawn_pos, 0, true) as PlayerController
	if _local_player:
		camera.set_target(_local_player)
		camera.snap_to_target()


func _get_spawn_point(index: int) -> Vector2:
	var children: Array = spawn_points.get_children()
	if index < children.size():
		return children[index].global_position
	return Vector2.ZERO


func _count_players() -> int:
	return get_tree().get_nodes_in_group("player").size()


func _update_player_count() -> void:
	player_count.text = "Players: %d/8" % _count_players()


func _prompt_code() -> String:
	## In production this is a UI dialog.  In debug, we use a hard-coded test code.
	return OS.get_environment("LUMORA_TEST_CODE")   # Set env var for CLI testing
