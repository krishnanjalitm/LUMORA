## GameSession — Authoritative Match State (Server-Side)
##
## Runs ONLY on the ENet host / dedicated server.
## Maintains the canonical state of all players every tick.
## Clients are only trusted to send INPUT — all game state is computed here.
##
## Responsibilities:
##   • Tick all player states using validated input
##   • Detect and process hits (lag-compensated hitboxes)
##   • Broadcast world state to all peers at 60 Hz (unreliable_ordered)
##   • Reliable-broadcast important events (fire, damage, death)
##   • Manage match timer and victory conditions
##
## Binary world-state wire format (per player):
##   peer_id u32 | pos_x f32 | pos_y f32 | vel_x f32 | vel_y f32
##   facing s8 | flags u8 | hp f32 | weapon_id u8
##   Total: 26 bytes per player

class_name GameSession
extends Node

# ── Constants ──────────────────────────────────────────────────────────────────

const C := preload("res://scripts/utilities/LumoraConstants.gd")
const BYTES_PER_PLAYER: int = 26

## State flags (mirrors PlayerSnapshot flags)
const FLAG_GROUNDED:    int = 1 << 0
const FLAG_WALL_SLIDE:  int = 1 << 1
const FLAG_DASHING:     int = 1 << 2
const FLAG_DEAD:        int = 1 << 3

# ── Signals ────────────────────────────────────────────────────────────────────

signal player_input_received(peer_id: int, input: Dictionary)

# ── Player Record ──────────────────────────────────────────────────────────────

class PlayerRecord:
	var peer_id:      int
	var pos:          Vector2
	var vel:          Vector2
	var facing:       int   = 1
	var hp:           float = 100.0
	var weapon_id:    int   = 0
	var is_grounded:  bool  = false
	var is_dashing:   bool  = false
	var wall_slide:   bool  = false
	var is_dead:      bool  = false
	var respawn_timer:float = 0.0
	var last_input:   Dictionary = {}

	func to_snapshot() -> Dictionary:
		return {
			"pos":        pos,
			"vel":        vel,
			"facing":     facing,
			"grounded":   is_grounded,
			"wall_slide": wall_slide,
			"dashing":    is_dashing,
			"hp":         hp,
			"weapon_id":  weapon_id,
		}

# ── State ──────────────────────────────────────────────────────────────────────

var _players:        Dictionary = {}   # peer_id → PlayerRecord
var _match_active:   bool       = false
var _match_timer:    float      = 0.0
var _match_duration: float      = 600.0
var _broadcast_timer:float      = 0.0
var _broadcast_rate: float      = 1.0 / 60.0   ## 60 Hz broadcast

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _physics_process(delta: float) -> void:
	if not _match_active:
		return
	if not multiplayer.is_server():
		return

	_tick_match(delta)
	_broadcast_timer += delta
	if _broadcast_timer >= _broadcast_rate:
		_broadcast_timer = 0.0
		_broadcast_world_state()


# ── Public API ─────────────────────────────────────────────────────────────────

## Start a new match.
func start_match(config: Dictionary) -> void:
	_match_active   = true
	_match_timer    = 0.0
	_match_duration = config.get("duration", 600.0)
	_players.clear()

	for pid in config.get("players", []):
		var rec          := PlayerRecord.new()
		rec.peer_id       = int(pid)
		rec.pos           = config.get("spawn_positions", {}).get(str(pid), Vector2.ZERO)
		rec.hp            = C.DEFAULT_MAX_HEALTH
		_players[rec.peer_id] = rec

	if OS.is_debug_build():
		print("[GameSession] Match started with %d players" % _players.size())


## Apply decoded input from a client peer.
func apply_player_input(peer_id: int, input: Dictionary) -> void:
	var rec: PlayerRecord = _players.get(peer_id, null)
	if rec == null or rec.is_dead:
		return
	rec.last_input = input
	player_input_received.emit(peer_id, input)


## Apply validated damage (called by server-side hit detection).
func apply_damage(target_id: int, damage: float, attacker_id: int, weapon_id: int, pos: Vector2) -> void:
	var rec: PlayerRecord = _players.get(target_id, null)
	if rec == null or rec.is_dead:
		return

	rec.hp -= damage
	if rec.hp <= 0.0:
		rec.hp     = 0.0
		rec.is_dead = true
		rec.respawn_timer = C.RESPAWN_DURATION
		NetworkSyncManager._rpc_player_died.rpc(target_id, attacker_id, weapon_id)
		if OS.is_debug_build():
			print("[GameSession] Player %d killed by %d" % [target_id, attacker_id])

	# Authoritative damage broadcast
	NetworkSyncManager._rpc_apply_damage.rpc(target_id, damage, false, attacker_id, weapon_id, pos)


## Serialise world state to PackedByteArray.
func serialize_world_state() -> PackedByteArray:
	var count: int = _players.size()
	var buf := PackedByteArray()
	buf.resize(4 + count * BYTES_PER_PLAYER)
	buf.encode_u32(0, count)

	var offset: int = 4
	for rec in _players.values():
		buf.encode_u32(offset,      rec.peer_id)
		buf.encode_float(offset+4,  rec.pos.x)
		buf.encode_float(offset+8,  rec.pos.y)
		buf.encode_float(offset+12, rec.vel.x)
		buf.encode_float(offset+16, rec.vel.y)
		buf.encode_s8(offset+20,    rec.facing)
		var flags: int = 0
		if rec.is_grounded: flags |= FLAG_GROUNDED
		if rec.wall_slide:  flags |= FLAG_WALL_SLIDE
		if rec.is_dashing:  flags |= FLAG_DASHING
		if rec.is_dead:     flags |= FLAG_DEAD
		buf.encode_u8(offset+21,    flags)
		buf.encode_float(offset+22, rec.hp)
		buf.encode_u8(offset+24,    rec.weapon_id)
		buf.encode_u8(offset+25,    0)   # padding
		offset += BYTES_PER_PLAYER

	return buf


## Deserialise world state from PackedByteArray.
func deserialize_world_state(buf: PackedByteArray) -> Dictionary:
	if buf.size() < 4:
		return {}
	var count:   int = buf.decode_u32(0)
	var players: Dictionary = {}
	var offset:  int = 4

	for i in range(count):
		if offset + BYTES_PER_PLAYER > buf.size():
			break
		var pid:    int = buf.decode_u32(offset)
		var pos_x:  float = buf.decode_float(offset+4)
		var pos_y:  float = buf.decode_float(offset+8)
		var vel_x:  float = buf.decode_float(offset+12)
		var vel_y:  float = buf.decode_float(offset+16)
		var facing: int   = buf.decode_s8(offset+20)
		var flags:  int   = buf.decode_u8(offset+21)
		var hp:     float = buf.decode_float(offset+22)
		var wid:    int   = buf.decode_u8(offset+24)

		players[str(pid)] = {
			"pos":        Vector2(pos_x, pos_y),
			"vel":        Vector2(vel_x, vel_y),
			"facing":     facing,
			"grounded":   bool(flags & FLAG_GROUNDED),
			"wall_slide": bool(flags & FLAG_WALL_SLIDE),
			"dashing":    bool(flags & FLAG_DASHING),
			"dead":       bool(flags & FLAG_DEAD),
			"hp":         hp,
			"weapon_id":  wid,
		}
		offset += BYTES_PER_PLAYER

	return { "players": players }


# ── Private: Match Tick ───────────────────────────────────────────────────────

func _tick_match(delta: float) -> void:
	_match_timer += delta

	for rec in _players.values():
		if rec.is_dead:
			rec.respawn_timer -= delta
			if rec.respawn_timer <= 0.0:
				_respawn_player(rec)
			continue

		## Simple physics integration on server
		## (mirrors PlayerController logic for authority)
		_integrate_player(rec, delta)

	if _match_timer >= _match_duration:
		_end_match()


func _integrate_player(rec: PlayerRecord, delta: float) -> void:
	var input: Dictionary = rec.last_input

	## Horizontal
	var h: int = (1 if input.get("right", false) else 0) - (1 if input.get("left", false) else 0)
	var target_x: float = float(h) * (C.SPRINT_SPEED if input.get("sprint", false) else C.WALK_SPEED)
	rec.vel.x = move_toward(rec.vel.x, target_x, 1600.0 * delta)

	## Gravity
	if not rec.is_grounded:
		rec.vel.y = minf(rec.vel.y + C.GRAVITY * delta, C.MAX_FALL_SPEED)

	## Facing
	if h != 0:
		rec.facing = h

	## Integrate position
	rec.pos += rec.vel * delta
	rec.is_grounded = rec.pos.y >= 400.0   ## Simple floor check (map-dependent in Phase 5+)
	if rec.is_grounded and rec.vel.y > 0.0:
		rec.pos.y = 400.0
		rec.vel.y = 0.0


func _respawn_player(rec: PlayerRecord) -> void:
	rec.is_dead   = false
	rec.hp        = C.DEFAULT_MAX_HEALTH
	rec.pos       = Vector2(randf_range(-200, 200), 300.0)
	rec.vel       = Vector2.ZERO
	NetworkSyncManager._rpc_player_spawned.rpc(rec.peer_id, rec.pos, rec.weapon_id)


func _end_match() -> void:
	_match_active = false
	var results: Dictionary = {}
	for rec in _players.values():
		results[str(rec.peer_id)] = { "hp": rec.hp }
	NetworkSyncManager._rpc_match_end.rpc(results)
	if OS.is_debug_build():
		print("[GameSession] Match ended.")


func _broadcast_world_state() -> void:
	var state: PackedByteArray = serialize_world_state()
	NetworkSyncManager._rpc_broadcast_world_state.rpc(state, NetworkClock.tick)
