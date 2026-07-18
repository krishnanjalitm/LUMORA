## StatusEffectManager — Applies & Ticks Status Effects on a Player
##
## Attach as a child of PlayerController alongside HealthSystem.
## Every active StatusEffect is ticked in _process().
## Burn DoT calls HealthSystem.take_damage().
## Movement modifications (Slow, Freeze, Shock) expose read-only properties
## that PlayerController queries to modify its speed/control.

class_name StatusEffectManager
extends Node

# ── Constants ──────────────────────────────────────────────────────────────────

const BURN_TICK_INTERVAL: float = 0.5   # Burn damages every 0.5s

# ── State ──────────────────────────────────────────────────────────────────────

## Active effects keyed by StatusEffect.Type
var _effects: Dictionary = {}   # Type → StatusEffect
var _burn_tick_timer: float = 0.0

## Cached speed multiplier for PlayerController to read (1.0 = normal)
var speed_multiplier: float = 1.0

## True when player cannot move (freeze / shock)
var is_immobilized: bool = false

## True when void mark is active (amplified damage on next hit)
var has_void_mark: bool = false

# ── Node References ────────────────────────────────────────────────────────────

@onready var health: HealthSystem = get_parent().get_node("HealthSystem")

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	if _effects.is_empty():
		return

	_burn_tick_timer -= delta

	var to_remove: Array[StatusEffect.Type] = []

	for effect_type in _effects:
		var effect: StatusEffect = _effects[effect_type]
		if not effect.tick(delta):
			to_remove.append(effect_type)
			continue

		match effect_type:
			StatusEffect.Type.BURN:
				_tick_burn(effect, delta)

	for t in to_remove:
		_remove_effect(t)

	_recalculate_modifiers()


# ── Public API ─────────────────────────────────────────────────────────────────

## Apply a StatusEffect. If same type already active, refresh duration.
func apply(effect: StatusEffect) -> void:
	if health != null and health.is_dead:
		return

	var owner_id: int = _get_owner_id()

	if _effects.has(effect.type):
		# Refresh — take longer of current vs new
		var existing: StatusEffect = _effects[effect.type]
		existing.elapsed  = min(existing.elapsed, effect.duration - (effect.duration - existing.elapsed))
		existing.elapsed  = max(0.0, existing.elapsed - (effect.duration - existing.duration))
		existing.duration = max(existing.duration - existing.elapsed, effect.duration)
		existing.elapsed  = 0.0
	else:
		_effects[effect.type] = effect
		EventBus.status_effect_applied.emit(owner_id, effect.type, effect.duration)
		EventBus.sfx_play_requested.emit(StatusEffect.TYPE_SFX.get(effect.type, ""), global_position)

		if effect.type == StatusEffect.Type.KNOCKBACK and get_parent() is PlayerController:
			_apply_knockback_impulse(effect)

	_recalculate_modifiers()


## Remove a specific status effect immediately.
func remove(effect_type: StatusEffect.Type) -> void:
	_remove_effect(effect_type)
	_recalculate_modifiers()


## Clear all effects (respawn, etc.)
func clear_all() -> void:
	for t in _effects.keys():
		EventBus.status_effect_removed.emit(_get_owner_id(), t)
	_effects.clear()
	_recalculate_modifiers()


## Returns true if the given effect type is currently active.
func has_effect(t: StatusEffect.Type) -> bool:
	return _effects.has(t)


# ── Private ────────────────────────────────────────────────────────────────────

func _tick_burn(effect: StatusEffect, delta: float) -> void:
	if _burn_tick_timer > 0.0:
		return
	_burn_tick_timer = BURN_TICK_INTERVAL
	if health != null:
		health.take_damage(effect.magnitude * BURN_TICK_INTERVAL,
			effect.attacker_id, -1, get_parent().global_position, false)


func _remove_effect(t: StatusEffect.Type) -> void:
	if _effects.has(t):
		EventBus.status_effect_removed.emit(_get_owner_id(), t)
		_effects.erase(t)


func _recalculate_modifiers() -> void:
	speed_multiplier = 1.0
	is_immobilized   = false
	has_void_mark    = false

	if _effects.has(StatusEffect.Type.SLOW):
		speed_multiplier *= _effects[StatusEffect.Type.SLOW].magnitude

	if _effects.has(StatusEffect.Type.FREEZE) or _effects.has(StatusEffect.Type.SHOCK):
		is_immobilized = true

	if _effects.has(StatusEffect.Type.VOID_MARK):
		has_void_mark = true


func _apply_knockback_impulse(effect: StatusEffect) -> void:
	var pc := get_parent() as PlayerController
	if pc == null:
		return
	# magnitude encodes speed; direction is encoded in attacker_to_victim
	# We approximate direction from the attacker — PlayerController handles apply
	var kb_dir: Vector2 = (pc.global_position - Vector2.ZERO).normalized()
	pc.velocity += kb_dir * effect.magnitude


func _get_owner_id() -> int:
	var parent: Node = get_parent()
	if parent is PlayerController:
		return (parent as PlayerController).peer_id
	return -1
