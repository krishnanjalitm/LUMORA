## StatusEffect — Applied Conditions (Burn, Freeze, Slow, Shock, etc.)
##
## A lightweight data container + processor attached to HealthSystem.
## Multiple effects can stack independently; same type refreshes duration.
##
## Usage:
##   var se := StatusEffect.new(StatusEffect.Type.BURN, 3.0, 8.0, attacker_id)
##   health_system.apply_status(se)

class_name StatusEffect
extends RefCounted

# ── Enum ───────────────────────────────────────────────────────────────────────

enum Type {
	BURN,       # Fire — damage over time
	FREEZE,     # Ice  — immobilize briefly
	SLOW,       # Ice/Wind — reduced move speed
	SHOCK,      # Lightning — interrupt & brief stun
	KNOCKBACK,  # Wind — velocity impulse (applied once)
	VOID_MARK,  # Shadow — amplifies next hit damage
	BLINDED,    # Light — brief flash, reduced aim
}

# ── Visual colors per type ─────────────────────────────────────────────────────

const TYPE_COLORS: Dictionary = {
	Type.BURN     : Color(1.0,  0.4,  0.05),
	Type.FREEZE   : Color(0.5,  0.9,  1.0),
	Type.SLOW     : Color(0.6,  0.8,  1.0),
	Type.SHOCK    : Color(1.0,  0.95, 0.1),
	Type.KNOCKBACK: Color(0.7,  1.0,  0.7),
	Type.VOID_MARK: Color(0.55, 0.1,  0.8),
	Type.BLINDED  : Color(1.0,  0.98, 0.9),
}

## SFX IDs emitted when effect is first applied
const TYPE_SFX: Dictionary = {
	Type.BURN     : "sfx_burn_start",
	Type.FREEZE   : "sfx_freeze",
	Type.SLOW     : "sfx_slow",
	Type.SHOCK    : "sfx_shock",
	Type.KNOCKBACK: "sfx_knockback",
	Type.VOID_MARK: "sfx_void_mark",
	Type.BLINDED  : "sfx_blind",
}

# ── Properties ─────────────────────────────────────────────────────────────────

var type:           Type
var duration:       float   ## Total lifetime in seconds
var magnitude:      float   ## Meaning varies per type (damage/s, speed factor, etc.)
var attacker_id:    int
var elapsed:        float = 0.0

# ── Constructor ────────────────────────────────────────────────────────────────

func _init(p_type: Type, p_duration: float, p_magnitude: float, p_attacker_id: int) -> void:
	type        = p_type
	duration    = p_duration
	magnitude   = p_magnitude
	attacker_id = p_attacker_id


## True when this effect has expired.
func is_expired() -> bool:
	return elapsed >= duration


## Returns ratio remaining (1.0 = fresh, 0.0 = expired).
func remaining_ratio() -> float:
	return clamp(1.0 - elapsed / duration, 0.0, 1.0)


## Advance time. Returns true while still active.
func tick(delta: float) -> bool:
	elapsed += delta
	return not is_expired()
