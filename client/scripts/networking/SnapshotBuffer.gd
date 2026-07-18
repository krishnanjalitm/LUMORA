## SnapshotBuffer — Ring-buffer of world state snapshots
##
## Stores the last N authoritative server states and the last N local
## predicted states for reconciliation.
##
## A WorldSnapshot contains the states of ALL players at one tick:
##   { tick, players: { peer_id → PlayerSnapshot } }
##
## PlayerSnapshot keys (must match PlayerController.get_state_snapshot()):
##   pos, vel, facing, grounded, wall_slide, dashing, hp, weapon_id
##
## Used by ClientPrediction and ServerReconciliation.

class_name SnapshotBuffer
extends RefCounted

# ── Types ──────────────────────────────────────────────────────────────────────

## Per-player state at one tick
class PlayerSnapshot:
	var tick:       int
	var pos:        Vector2
	var vel:        Vector2
	var facing:     int
	var grounded:   bool
	var wall_slide: bool
	var dashing:    bool
	var hp:         float
	var weapon_id:  int

	func _init(t: int, snap: Dictionary) -> void:
		tick       = t
		pos        = snap.get("pos",        Vector2.ZERO)
		vel        = snap.get("vel",        Vector2.ZERO)
		facing     = snap.get("facing",     1)
		grounded   = snap.get("grounded",   false)
		wall_slide = snap.get("wall_slide", false)
		dashing    = snap.get("dashing",    false)
		hp         = snap.get("hp",         100.0)
		weapon_id  = snap.get("weapon_id",  0)

	func to_dict() -> Dictionary:
		return {
			"pos":        pos,
			"vel":        vel,
			"facing":     facing,
			"grounded":   grounded,
			"wall_slide": wall_slide,
			"dashing":    dashing,
			"hp":         hp,
			"weapon_id":  weapon_id,
		}

## Full world snapshot at one tick
class WorldSnapshot:
	var tick:    int
	var players: Dictionary   # peer_id (int) → PlayerSnapshot

	func _init(t: int) -> void:
		tick    = t
		players = {}

	func set_player(peer_id: int, snap: Dictionary) -> void:
		players[peer_id] = PlayerSnapshot.new(tick, snap)

	func get_player(peer_id: int) -> PlayerSnapshot:
		return players.get(peer_id, null)

# ── Constants ──────────────────────────────────────────────────────────────────

const BUFFER_SIZE: int = 64   ## Must be power of 2 for efficient masking

# ── State ──────────────────────────────────────────────────────────────────────

var _server_snaps:  Array = []   ## WorldSnapshot — server-authoritative
var _predict_snaps: Array = []   ## WorldSnapshot — local predictions
var _server_head:   int   = 0
var _predict_head:  int   = 0

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _init() -> void:
	_server_snaps.resize(BUFFER_SIZE)
	_predict_snaps.resize(BUFFER_SIZE)


# ── Server Snapshots ──────────────────────────────────────────────────────────

## Store an authoritative server snapshot.
func push_server(snap: WorldSnapshot) -> void:
	_server_snaps[snap.tick % BUFFER_SIZE] = snap
	_server_head = maxi(_server_head, snap.tick)


## Retrieve server snapshot at tick (or null).
func get_server(tick: int) -> WorldSnapshot:
	var s = _server_snaps[tick % BUFFER_SIZE]
	if s is WorldSnapshot and s.tick == tick:
		return s
	return null


## Latest known server tick.
func server_head() -> int:
	return _server_head


# ── Prediction Snapshots ──────────────────────────────────────────────────────

## Store a local predicted snapshot.
func push_prediction(snap: WorldSnapshot) -> void:
	_predict_snaps[snap.tick % BUFFER_SIZE] = snap
	_predict_head = maxi(_predict_head, snap.tick)


## Retrieve predicted snapshot at tick (or null).
func get_prediction(tick: int) -> WorldSnapshot:
	var s = _predict_snaps[tick % BUFFER_SIZE]
	if s is WorldSnapshot and s.tick == tick:
		return s
	return null


## Clear predictions from a tick onwards (after reconciliation rewind).
func clear_predictions_from(tick: int) -> void:
	var t: int = tick
	while t <= _predict_head:
		_predict_snaps[t % BUFFER_SIZE] = null
		t += 1
	_predict_head = tick - 1
