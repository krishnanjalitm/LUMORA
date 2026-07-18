## NetworkSyncManager — Central Multiplayer Orchestrator
##
## Autoload singleton.  The single coordinator for all networked gameplay:
##
##   • Manages ENet peer session (already scaffolded in NetworkManager)
##   • Runs the 20 Hz input broadcast (sends input batches to server)
##   • Receives and unpacks server state snapshots (60 Hz)
##   • Routes snapshot data to:
##       - SnapshotBuffer (store authority)
##       - ServerReconciliation (correct local player)
##       - PlayerReplica nodes (update remote visuals)
##   • Owns NetworkedSpawner (player/projectile lifecycle)
##   • Updates NetworkClock with server tick on every received packet
##
## Add to autoloads in project.godot:
##   NetworkSyncManager="*res://scripts/networking/NetworkSyncManager.gd"

extends Node

# ── Constants ──────────────────────────────────────────────────────────────────

const C := preload("res://scripts/utilities/LumoraConstants.gd")

## How often we send input to the server (Hz)
const SEND_RATE:          float = 1.0 / 20.0
## How often we request a full world state (Hz) — fills gaps on reconnect
const FULL_STATE_RATE:    float = 1.0 / 5.0

## ENet channel IDs
const CHAN_INPUT:       int = 0   ## unreliable_ordered — input frames
const CHAN_RELIABLE:    int = 1   ## reliable — important events (fire, hit, death)
const CHAN_SNAPSHOT:    int = 2   ## unreliable_ordered — world state broadcast

# ── References ─────────────────────────────────────────────────────────────────

var _local_player:     PlayerController = null
var _buffer:           SnapshotBuffer   = SnapshotBuffer.new()
var _prediction:       ClientPrediction
var _reconciliation:   ServerReconciliation
var _replicas:         Dictionary = {}   # peer_id → PlayerReplica

# ── Timers ─────────────────────────────────────────────────────────────────────

var _send_timer:       float = 0.0
var _full_state_timer: float = 0.0

# ── Pending input queue (one per send interval) ───────────────────────────────

var _pending_input:    PackedByteArray = PackedByteArray()

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Create sub-systems
	_prediction     = ClientPrediction.new()
	_reconciliation = ServerReconciliation.new()
	add_child(_prediction)
	add_child(_reconciliation)

	# Wire ENet events
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

	# Wire NetworkManager WS messages
	NetworkManager.message_received.connect(_on_ws_message)


func _process(delta: float) -> void:
	_send_timer       += delta
	_full_state_timer += delta

	# Send input batch at 20 Hz
	if _send_timer >= SEND_RATE:
		_send_timer = 0.0
		if _pending_input.size() > 0 and multiplayer.multiplayer_peer != null:
			_rpc_send_input.rpc_id(1, _pending_input, NetworkClock.tick)
			_pending_input = PackedByteArray()

	# Request full state refresh periodically (recovery after packet loss)
	if _full_state_timer >= FULL_STATE_RATE:
		_full_state_timer = 0.0
		if multiplayer.multiplayer_peer != null and not multiplayer.is_server():
			_rpc_request_full_state.rpc_id(1)


# ── Public API ─────────────────────────────────────────────────────────────────

## Bind the local player once it enters the scene.
func bind_local_player(player: PlayerController) -> void:
	_local_player = player
	_prediction.bind(player, _buffer)
	_reconciliation.bind(player, _buffer, _prediction)

	if OS.is_debug_build():
		print("[NSM] Local player bound: peer_id=%d" % player.peer_id)


## Called by ClientPrediction to queue input for broadcast.
func send_input(data: PackedByteArray, _tick: int) -> void:
	_pending_input = data   ## Overwrite; latest wins within send interval


## Register a replica node for a remote peer.
func register_replica(peer_id: int, replica: PlayerReplica) -> void:
	_replicas[peer_id] = replica


## Unregister a replica (peer disconnected / dead).
func unregister_replica(peer_id: int) -> void:
	_replicas.erase(peer_id)


## Return current ping in ms.
func get_ping() -> int:
	return NetworkClock.rtt_ms


# ── RPC: Client → Server ──────────────────────────────────────────────────────

@rpc("any_peer", "unreliable_ordered", "call_remote", 0)
func _rpc_send_input(data: PackedByteArray, client_tick: int) -> void:
	## Server side: decode and process input from the sending peer
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	_server_process_input(sender_id, data, client_tick)


@rpc("any_peer", "reliable", "call_remote", 1)
func _rpc_request_full_state() -> void:
	if not multiplayer.is_server():
		return
	var req_id: int = multiplayer.get_remote_sender_id()
	_server_send_full_state_to(req_id)


@rpc("any_peer", "reliable", "call_remote", 1)
func _rpc_fire_weapon(shooter_id: int, weapon_id: int, attack_type: int,
		spawn_pos: Vector2, direction: Vector2) -> void:
	if not multiplayer.is_server():
		return
	# Server validates and rebroadcasts
	_rpc_broadcast_fire.rpc(shooter_id, weapon_id, attack_type, spawn_pos, direction)


# ── RPC: Server → Clients ─────────────────────────────────────────────────────

@rpc("authority", "unreliable_ordered", "call_local", 2)
func _rpc_broadcast_world_state(state_bytes: PackedByteArray, server_tick: int) -> void:
	if multiplayer.is_server():
		return
	NetworkClock.set_server_tick(server_tick)
	_client_apply_world_state(state_bytes, server_tick)


@rpc("authority", "reliable", "call_local", 1)
func _rpc_broadcast_fire(shooter_id: int, weapon_id: int, attack_type: int,
		spawn_pos: Vector2, direction: Vector2) -> void:
	if shooter_id == NetworkManager.local_peer_id:
		return   ## Local player already sees their own projectile
	_spawn_remote_projectile(shooter_id, weapon_id, attack_type, spawn_pos, direction)


@rpc("authority", "reliable", "call_local", 1)
func _rpc_player_spawned(peer_id: int, pos: Vector2, weapon_id: int) -> void:
	EventBus.player_spawned.emit(peer_id, pos)
	if peer_id != NetworkManager.local_peer_id:
		NetworkedSpawner.spawn_remote_player(peer_id, pos, weapon_id)


@rpc("authority", "reliable", "call_local", 1)
func _rpc_player_died(victim_id: int, killer_id: int, weapon_id: int) -> void:
	EventBus.player_killed.emit(victim_id, killer_id, weapon_id)
	if _replicas.has(victim_id):
		_replicas[victim_id].visible = false


@rpc("authority", "reliable", "call_local", 1)
func _rpc_apply_damage(target_id: int, damage: float, is_crit: bool,
		killer_id: int, weapon_id: int, pos: Vector2) -> void:
	## Authoritative damage — only process if this client owns the target
	if target_id != NetworkManager.local_peer_id:
		# Update replica health bar only
		EventBus.damage_dealt.emit(target_id, damage, is_crit, pos)
		return
	## Local player took a hit
	if _local_player and _local_player.health_system:
		_local_player.health_system.take_damage(damage, killer_id, weapon_id, pos, false)


@rpc("authority", "reliable", "call_local", 1)
func _rpc_match_start(config: Dictionary) -> void:
	GameManager.start_match(config)


@rpc("authority", "reliable", "call_local", 1)
func _rpc_match_end(results: Dictionary) -> void:
	GameManager.end_match(results)


# ── Server-Side Logic ─────────────────────────────────────────────────────────

## Process input from a client peer (server authoritative tick).
func _server_process_input(peer_id: int, data: PackedByteArray, _client_tick: int) -> void:
	var frames: Array[Dictionary] = InputSerializer.decode_batch(data)
	if frames.is_empty():
		return
	# Apply the LATEST frame (first in batch = most recent)
	var input: Dictionary = frames[0]
	GameSession.apply_player_input(peer_id, input)


## Build and send full world state to a specific peer.
func _server_send_full_state_to(peer_id: int) -> void:
	var state: PackedByteArray = GameSession.serialize_world_state()
	_rpc_broadcast_world_state.rpc_id(peer_id, state, NetworkClock.tick)


# ── Client-Side: Apply World State ───────────────────────────────────────────

func _client_apply_world_state(bytes: PackedByteArray, server_tick: int) -> void:
	var state: Dictionary = GameSession.deserialize_world_state(bytes)
	if state.is_empty():
		return

	# Build WorldSnapshot
	var world_snap := SnapshotBuffer.WorldSnapshot.new(server_tick)
	for pid in state.get("players", {}).keys():
		var player_data: Dictionary = state.players[pid]
		world_snap.set_player(int(pid), player_data)

	_buffer.push_server(world_snap)

	# Reconcile local player
	_reconciliation.reconcile(world_snap)

	# Update replicas
	for pid_str in state.get("players", {}).keys():
		var pid: int = int(pid_str)
		if pid == NetworkManager.local_peer_id:
			continue
		var snap_data: Dictionary = state.players[pid_str]
		var snap := SnapshotBuffer.PlayerSnapshot.new(server_tick, snap_data)
		if _replicas.has(pid):
			_replicas[pid].push_snapshot(snap)


# ── Remote Projectile Spawning ────────────────────────────────────────────────

func _spawn_remote_projectile(shooter_id: int, weapon_id: int, _attack_type: int,
		spawn_pos: Vector2, direction: Vector2) -> void:
	var config := {
		"shooter_id":  shooter_id,
		"weapon_id":   weapon_id,
		"damage":      0.0,   ## Client-side replica — no damage; server handles it
		"speed":       500.0,
		"direction":   direction,
		"lifetime":    2.0,
		"pierce_count":0,
		"gravity_scale": 0.0,
		"vfx_color":   Color.WHITE,
		"sfx_hit":     "",
		"can_crit":    false,
	}
	ProjectilePool.fire(config, spawn_pos)


# ── ENet Callbacks ────────────────────────────────────────────────────────────

func _on_peer_connected(id: int) -> void:
	EventBus.player_connected.emit(id, "")
	if OS.is_debug_build():
		print("[NSM] Peer connected: %d" % id)


func _on_peer_disconnected(id: int) -> void:
	EventBus.player_disconnected.emit(id)
	NetworkedSpawner.despawn_remote_player(id)
	unregister_replica(id)
	if OS.is_debug_build():
		print("[NSM] Peer disconnected: %d" % id)


func _on_connected_to_server() -> void:
	NetworkManager.local_peer_id = multiplayer.get_unique_id()
	_set_status_connected()


func _on_server_disconnected() -> void:
	EventBus.server_disconnected.emit("enet_disconnect")
	_schedule_reconnect()


func _on_ws_message(channel: String, data: Dictionary) -> void:
	match channel:
		"game:session_info":
			_handle_session_info(data)
		"game:ping":
			var rtt: int = data.get("rtt_ms", 0)
			NetworkClock.update_rtt(rtt)
			EventBus.ping_updated.emit(rtt)


func _handle_session_info(data: Dictionary) -> void:
	var server_ip:   String = data.get("server_ip",   "127.0.0.1")
	var server_port: int    = data.get("server_port",  7777)
	var is_host:     bool   = data.get("is_host",     false)

	if is_host:
		NetworkManager.host_game(server_port)
	else:
		NetworkManager.join_game(server_ip, server_port)


func _set_status_connected() -> void:
	EventBus.server_connected.emit()


func _schedule_reconnect() -> void:
	NetworkManager._schedule_reconnect()
