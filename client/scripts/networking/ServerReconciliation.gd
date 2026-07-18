## ServerReconciliation — Correct Prediction Errors Against Server Authority
##
## Called by NetworkSyncManager when a server state snapshot arrives.
##
## Algorithm (Gabriel Gambetta style):
##   1. Receive server snapshot at tick T_s
##   2. Find our predicted state at T_s from SnapshotBuffer
##   3. Compare position error
##   4. If error > threshold: rewind player to server state at T_s,
##      re-simulate all inputs from T_s → NetworkClock.tick
##      (replaying stored input frames from ClientPrediction)
##   5. If error ≤ threshold: blend difference smoothly
##
## Important:
##   Re-simulation uses the SAME physics logic as PlayerController
##   via simulate_tick() so prediction == reconciliation.

class_name ServerReconciliation
extends Node

# ── Constants ──────────────────────────────────────────────────────────────────

const C := preload("res://scripts/utilities/LumoraConstants.gd")

## Error below this (pixels) → smooth blend, no rewind.
const BLEND_THRESHOLD:  float = 3.0
## Error above this (pixels) → hard snap, then re-sim.
const REWIND_THRESHOLD: float = 80.0
## Blend speed (pixels/s damping) for small corrections.
const BLEND_SPEED:      float = 600.0

# ── References ─────────────────────────────────────────────────────────────────

var _player:     PlayerController = null
var _buffer:     SnapshotBuffer   = null
var _prediction: ClientPrediction = null

# ── State ──────────────────────────────────────────────────────────────────────

var _correction_vel: Vector2 = Vector2.ZERO   ## Smooth blend velocity

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	set_process(true)


func _process(delta: float) -> void:
	# Apply any pending smooth correction
	if _correction_vel.length_squared() > 1.0 and _player != null:
		var step: Vector2 = _correction_vel * delta
		_player.global_position += step
		_correction_vel        = _correction_vel.move_toward(Vector2.ZERO, BLEND_SPEED * delta)


# ── Public API ─────────────────────────────────────────────────────────────────

func bind(player: PlayerController, buffer: SnapshotBuffer, prediction: ClientPrediction) -> void:
	_player     = player
	_buffer      = buffer
	_prediction  = prediction


## Called when we receive a full server WorldSnapshot.
func reconcile(server_snap: SnapshotBuffer.WorldSnapshot) -> void:
	if _player == null:
		return

	var server_player: SnapshotBuffer.PlayerSnapshot = server_snap.get_player(_player.peer_id)
	if server_player == null:
		return

	var s_tick: int     = server_snap.tick
	var s_pos:  Vector2 = server_player.pos

	# Find our predicted state at the same tick
	var predicted: SnapshotBuffer.WorldSnapshot = _buffer.get_prediction(s_tick)
	if predicted == null:
		# No prediction for that tick — just apply server state
		_hard_snap(server_player)
		return

	var p_snap: SnapshotBuffer.PlayerSnapshot = predicted.get_player(_player.peer_id)
	var p_pos:  Vector2 = p_snap.pos if p_snap else _player.global_position
	var error:  float   = s_pos.distance_to(p_pos)

	if OS.is_debug_build() and error > 1.0:
		pass # print("[Reconcile] tick=%d error=%.1fpx" % [s_tick, error])

	if error <= BLEND_THRESHOLD:
		# Good enough — accumulate smooth correction
		_correction_vel += (s_pos - p_pos) * 4.0
		return

	if error >= REWIND_THRESHOLD:
		# Large desync — hard snap + full re-simulation
		_hard_snap(server_player)
		_resimulate_from(s_tick)
		return

	# Medium error — smooth correction
	_correction_vel = (s_pos - p_pos) * 8.0
	# Also correct velocity drift
	_player.velocity = _player.velocity.lerp(server_player.vel, 0.4)


# ── Private ────────────────────────────────────────────────────────────────────

func _hard_snap(snap: SnapshotBuffer.PlayerSnapshot) -> void:
	_player.global_position = snap.pos
	_player.velocity        = snap.vel
	_correction_vel         = Vector2.ZERO

	if OS.is_debug_build():
		print("[Reconcile] Hard snap at tick %d pos=%v" % [snap.tick, snap.pos])


func _resimulate_from(start_tick: int) -> void:
	if _prediction == null:
		return

	var current_tick: int = NetworkClock.tick
	_buffer.clear_predictions_from(start_tick)

	# Re-simulate each tick from start_tick to current_tick
	for t in range(start_tick + 1, current_tick + 1):
		var encoded: PackedByteArray = _prediction.get_input_at(t)
		if encoded.size() == 0:
			continue

		var frames: Array[Dictionary] = InputSerializer.decode_batch(
			# single frame encode wrapper
			InputSerializer.encode_batch([encoded])
		)
		if frames.is_empty():
			continue

		var input: Dictionary = frames[0]
		_player.inject_remote_input(input)
		_player.simulate_tick(NetworkClock.TICK_DELTA)

		# Store new prediction
		var new_snap := SnapshotBuffer.WorldSnapshot.new(t)
		new_snap.set_player(_player.peer_id, _player.get_state_snapshot())
		_buffer.push_prediction(new_snap)

	# Restore local input control
	_player.inject_remote_input({})
