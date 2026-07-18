## NetworkedSpawner — Spawn and Despawn Players/Projectiles Across the Network
##
## Autoload singleton.
## When NetworkSyncManager receives player_spawned, it calls this node to
## instantiate either the local PlayerController or a PlayerReplica.
##
## Also handles map loading when a session starts.
##
## Add to autoloads in project.godot:
##   NetworkedSpawner="*res://scripts/networking/NetworkedSpawner.gd"

extends Node

# ── Scene Paths ────────────────────────────────────────────────────────────────

const PLAYER_SCENE:  String = "res://scenes/characters/Player.tscn"
const REPLICA_SCENE: String = "res://scenes/networking/PlayerReplica.tscn"

# ── State ──────────────────────────────────────────────────────────────────────

var _local_peer_id: int     = -1
var _spawned:       Dictionary = {}   # peer_id → node

# ── Public API ─────────────────────────────────────────────────────────────────

## Spawn the local player or a remote replica at spawn_pos.
func spawn_player(peer_id: int, spawn_pos: Vector2, weapon_id: int, is_local: bool) -> Node:
	if _spawned.has(peer_id):
		push_warning("[Spawner] Peer %d already spawned" % peer_id)
		return _spawned[peer_id]

	var node: Node
	if is_local:
		node = _spawn_local_player(peer_id, spawn_pos, weapon_id)
	else:
		node = spawn_remote_player(peer_id, spawn_pos, weapon_id)

	if node:
		_spawned[peer_id] = node

	return node


## Spawn a remote replica.  Called by NetworkSyncManager on peer_spawned.
func spawn_remote_player(peer_id: int, spawn_pos: Vector2, weapon_id: int) -> PlayerReplica:
	if _spawned.has(peer_id):
		return null

	var scene: PackedScene = load(REPLICA_SCENE)
	if scene == null:
		push_error("[Spawner] Cannot load PlayerReplica scene.")
		return null

	var replica: PlayerReplica = scene.instantiate()
	replica.peer_id = peer_id
	replica.global_position = spawn_pos

	var level: Node = get_tree().current_scene
	if level:
		level.add_child(replica)

	_spawned[peer_id] = replica
	NetworkSyncManager.register_replica(peer_id, replica)

	if OS.is_debug_build():
		print("[Spawner] Spawned replica for peer %d" % peer_id)

	return replica


## Remove a remote player (disconnected / match ended).
func despawn_remote_player(peer_id: int) -> void:
	if not _spawned.has(peer_id):
		return
	var node: Node = _spawned[peer_id]
	if is_instance_valid(node):
		node.queue_free()
	_spawned.erase(peer_id)
	NetworkSyncManager.unregister_replica(peer_id)


## Despawn all players (match end, scene change).
func despawn_all() -> void:
	for pid in _spawned.keys():
		var node: Node = _spawned[pid]
		if is_instance_valid(node):
			node.queue_free()
	_spawned.clear()


# ── Private ────────────────────────────────────────────────────────────────────

func _spawn_local_player(peer_id: int, spawn_pos: Vector2, weapon_id: int) -> PlayerController:
	var scene: PackedScene = load(PLAYER_SCENE)
	if scene == null:
		push_error("[Spawner] Cannot load Player scene.")
		return null

	var player: PlayerController = scene.instantiate()
	player.peer_id         = peer_id
	player.is_local_player = true
	player.default_weapon_id = weapon_id
	player.global_position = spawn_pos

	var level: Node = get_tree().current_scene
	if level:
		level.add_child(player)

	# Bind to networking systems
	NetworkSyncManager.bind_local_player(player)

	# Bind camera
	var cam: LumoraCamera = level.get_node_or_null("LumoraCamera")
	if cam:
		cam.set_target(player)
		cam.snap_to_target()

	if OS.is_debug_build():
		print("[Spawner] Local player spawned: peer_id=%d weapon_id=%d" % [peer_id, weapon_id])

	return player
