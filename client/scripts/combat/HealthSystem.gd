## HealthSystem — Player Health, Damage, Death & Respawn
##
## Component attached to every PlayerController.
## Manages HP, invincibility frames, death, and respawn countdown.
## All damage flows through take_damage() — never modify _hp directly.
##
## Signals emitted on EventBus:
##   health_changed(player_id, current, max)
##   damage_dealt(player_id, amount, is_crit, position)
##   player_killed(victim_id, killer_id, weapon_id)

class_name HealthSystem
extends Node

# ── Signals ────────────────────────────────────────────────────────────────────

signal died(killer_id: int, weapon_id: int)
signal respawned
signal hp_changed(current: float, maximum: float)

# ── Constants ──────────────────────────────────────────────────────────────────

const C := preload("res://scripts/utilities/LumoraConstants.gd")

const CRIT_MULTIPLIER:    float = 1.75
const CRIT_CHANCE:        float = 0.08   # 8% base crit rate

# ── Exports ────────────────────────────────────────────────────────────────────

@export var max_hp:       float = 100.0
@export var respawn_time: float = 3.0

# ── State ──────────────────────────────────────────────────────────────────────

var hp:                  float = 100.0
var is_dead:             bool  = false
var is_invincible:       bool  = false
var _invincibility_timer:float = 0.0
var _respawn_timer:      float = 0.0
var _owner_id:           int   = -1   # peer_id of the owning PlayerController

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	hp = max_hp
	var parent: Node = get_parent()
	if parent is PlayerController:
		_owner_id = (parent as PlayerController).peer_id


func _process(delta: float) -> void:
	if _invincibility_timer > 0.0:
		_invincibility_timer -= delta
		if _invincibility_timer <= 0.0:
			is_invincible = false

	if is_dead and _respawn_timer > 0.0:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_do_respawn()


# ── Public API ─────────────────────────────────────────────────────────────────

## Apply damage. Returns actual damage dealt (0 if invincible/dead).
func take_damage(amount: float, attacker_id: int, weapon_id: int,
		hit_position: Vector2, can_crit: bool = true) -> float:
	if is_dead or is_invincible or amount <= 0.0:
		return 0.0

	var is_crit: bool  = can_crit and randf() < CRIT_CHANCE
	var final:   float = amount * (CRIT_MULTIPLIER if is_crit else 1.0)
	final              = min(final, hp)

	hp -= final
	hp  = max(0.0, hp)

	hp_changed.emit(hp, max_hp)
	EventBus.health_changed.emit(_owner_id, hp, max_hp)
	EventBus.damage_dealt.emit(_owner_id, final, is_crit, hit_position)

	if hp <= 0.0:
		_die(attacker_id, weapon_id)

	return final


## Apply healing. Cannot exceed max_hp.
func heal(amount: float) -> void:
	if is_dead:
		return
	hp = min(hp + amount, max_hp)
	hp_changed.emit(hp, max_hp)
	EventBus.health_changed.emit(_owner_id, hp, max_hp)


## Grant invincibility for `duration` seconds.
func grant_invincibility(duration: float) -> void:
	is_invincible        = true
	_invincibility_timer = duration


## Trigger instant death (e.g. fell off map).
func kill_instant(killer_id: int = -1) -> void:
	if is_dead:
		return
	hp = 0.0
	_die(killer_id, -1)


## Reset health fully (used on respawn / match start).
func reset() -> void:
	hp       = max_hp
	is_dead  = false
	is_invincible       = false
	_invincibility_timer = 0.0
	_respawn_timer       = 0.0
	hp_changed.emit(hp, max_hp)


# ── Private ────────────────────────────────────────────────────────────────────

func _die(killer_id: int, weapon_id: int) -> void:
	is_dead        = true
	_respawn_timer = respawn_time

	died.emit(killer_id, weapon_id)
	EventBus.player_killed.emit(_owner_id, killer_id, weapon_id)

	if OS.is_debug_build():
		print("[HealthSystem] Player %d killed by %d with weapon %d" % [_owner_id, killer_id, weapon_id])


func _do_respawn() -> void:
	is_dead = false
	hp      = max_hp
	grant_invincibility(C.INVINCIBILITY_FRAMES)

	respawned.emit()
	EventBus.player_respawned.emit(_owner_id)
	hp_changed.emit(hp, max_hp)
