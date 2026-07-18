## JetpackSystem — Jetpack Fuel & Thrust
##
## Manages jetpack fuel, activation, and particle effects.
## The actual velocity modification is applied in PlayerController
## based on is_active. This keeps physics authority in one place.
##
## Signals:
##   fuel_changed(ratio: float)   0.0–1.0 for HUD fuel gauge

class_name JetpackSystem
extends Node

# ── Signals ────────────────────────────────────────────────────────────────────

signal fuel_changed(ratio: float)
signal jetpack_activated
signal jetpack_deactivated

# ── Constants ──────────────────────────────────────────────────────────────────

const MAX_FUEL:      float = 2.5   # Seconds of thrust
const DRAIN_RATE:    float = 1.0   # Fuel per second while active
const RECHARGE_RATE: float = 0.6   # Fuel per second while grounded

## Minimum fuel required to start the jetpack
const MIN_START_FUEL: float = 0.1

# ── State ──────────────────────────────────────────────────────────────────────

var is_active: bool  = false
var fuel:      float = MAX_FUEL

# ── Node References ────────────────────────────────────────────────────────────

@onready var particles: GPUParticles2D = $JetpackParticles

# ── Public API ─────────────────────────────────────────────────────────────────

## Called every physics frame from PlayerController.
func process_jetpack(want_thrust: bool, is_grounded: bool, delta: float) -> void:
	if is_grounded:
		# Recharge when on the ground
		_set_active(false)
		_recharge(delta)
		return

	if want_thrust and fuel >= MIN_START_FUEL:
		_set_active(true)
		_drain(delta)
	else:
		_set_active(false)
		# No passive recharge in air
		if fuel < MAX_FUEL and not is_grounded:
			pass   # Fuel only recharges on the ground


## Force-reset (e.g. respawn).
func reset() -> void:
	fuel = MAX_FUEL
	_set_active(false)
	fuel_changed.emit(1.0)


# ── Private ────────────────────────────────────────────────────────────────────

func _set_active(value: bool) -> void:
	if is_active == value:
		return
	is_active = value
	particles.emitting = value
	if value:
		jetpack_activated.emit()
	else:
		jetpack_deactivated.emit()


func _drain(delta: float) -> void:
	fuel = max(0.0, fuel - DRAIN_RATE * delta)
	fuel_changed.emit(fuel / MAX_FUEL)
	if fuel <= 0.0:
		_set_active(false)


func _recharge(delta: float) -> void:
	var old_fuel: float = fuel
	fuel = min(MAX_FUEL, fuel + RECHARGE_RATE * delta)
	if not is_equal_approx(old_fuel, fuel):
		fuel_changed.emit(fuel / MAX_FUEL)
