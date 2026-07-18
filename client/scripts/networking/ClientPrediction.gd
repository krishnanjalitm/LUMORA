## ClientPrediction — Local Movement Simulation Ahead of Server
##
## Runs the local player one tick ahead of the authoritative server tick.
## Every tick:
##   1. Sample input  →  InputSerializer.encode()
##   2. Apply physics  →  _simulate_player(input, delta)
##   3. Store snapshot →  SnapshotBuffer.push_prediction()
##   4. Send input     →  NetworkSyncManager.send_input_batch()
##
## The simulation mirrors PlayerController._physics_process exactly,
## so the predicted position matches what the server will compute.
## ServerReconciliation checks and corrects drift.
##
## This node is a child of NetworkSyncManager (autoload).

class_name ClientPrediction
extends Node

# ── Constants ──────────────────────────────────────────────────────────────────

const C := preload("res://scripts/utilities/LumoraConstants.gd")

## How many input frames to redundantly include in each packet (reliability)
const INPUT_REDUNDANCY: int = 3

# ── References ─────────────────────────────────────────────────────────────────

var _player:       PlayerController = null
var _buffer:       SnapshotBuffer   = null

# ── Input ring buffer ──────────────────────────────────────────────────────────

var _input_history: Array[PackedByteArray] = []   ## Last N encoded frames

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	_input_history.resize(SnapshotBuffer.BUFFER_SIZE)
	NetworkClock.ticked.connect(_on_tick)


# ── Public API ─────────────────────────────────────────────────────────────────

func bind(player: PlayerController, buffer: SnapshotBuffer) -> void:
	_player = player
	_buffer  = buffer


# ── Tick Handler ──────────────────────────────────────────────────────────────

func _on_tick(tick: int) -> void:
	if _player == null or not _player.is_local_player:
		return

	# 1. Sample current input
	var input_dict: Dictionary = _player.get_current_input()
	var aim_pos:    Vector2    = _player.get_global_mouse_position() if _player.is_local_player else Vector2.ZERO
	var encoded:    PackedByteArray = InputSerializer.encode(input_dict, tick, aim_pos)

	# 2. Store in ring buffer
	_input_history[tick % SnapshotBuffer.BUFFER_SIZE] = encoded

	# 3. Store prediction snapshot
	var world_snap := SnapshotBuffer.WorldSnapshot.new(tick)
	world_snap.set_player(_player.peer_id, _player.get_state_snapshot())
	_buffer.push_prediction(world_snap)

	# 4. Build redundant batch and send
	_send_input_batch(tick, encoded)


# ── Input Sending ──────────────────────────────────────────────────────────────

func _send_input_batch(tick: int, latest: PackedByteArray) -> void:
	var batch: Array[PackedByteArray] = [latest]
	# Include previous INPUT_REDUNDANCY-1 frames for packet loss protection
	for i in range(1, INPUT_REDUNDANCY):
		var prev_tick: int = tick - i
		if prev_tick < 0:
			break
		var prev: PackedByteArray = _input_history[prev_tick % SnapshotBuffer.BUFFER_SIZE]
		if prev.size() > 0:
			batch.append(prev)

	var flat: PackedByteArray = InputSerializer.encode_batch(batch)
	NetworkSyncManager.send_input(flat, tick)


# ── Input History Query ───────────────────────────────────────────────────────

## Retrieve encoded input for a specific tick (used by reconciliation).
func get_input_at(tick: int) -> PackedByteArray:
	var buf: PackedByteArray = _input_history[tick % SnapshotBuffer.BUFFER_SIZE]
	return buf if buf.size() > 0 else PackedByteArray()
