## DamageNumber — Floating damage text that rises and fades
##
## Spawned by WeaponHUD when EventBus.damage_dealt fires.
## Uses a pooled approach: DamageNumberPool manages recycling.
## Set up in DamageNumberPool.tscn as a CanvasLayer autoload child.

class_name DamageNumber
extends Node2D

# ── Constants ──────────────────────────────────────────────────────────────────

const RISE_SPEED:    float = 80.0
const LIFETIME:      float = 0.9
const CRIT_SCALE:    float = 1.65
const NORMAL_SCALE:  float = 1.0
const FONT_SIZE_NORMAL: int = 18
const FONT_SIZE_CRIT:   int = 26

# ── Node References ────────────────────────────────────────────────────────────

@onready var label: Label = $Label

# ── State ──────────────────────────────────────────────────────────────────────

var _active:   bool  = false
var _elapsed:  float = 0.0
var _velocity: Vector2 = Vector2.ZERO

# ── Pool Interface ─────────────────────────────────────────────────────────────

func activate(damage: float, is_crit: bool, world_pos: Vector2) -> void:
	_elapsed       = 0.0
	_active        = true
	visible        = true

	var spread_x: float = randf_range(-22.0, 22.0)
	_velocity      = Vector2(spread_x, -RISE_SPEED)

	global_position = world_pos

	var text: String = str(int(damage))
	if is_crit:
		text = "✦ " + text + "!"
	label.text = text

	# Color: crit = yellow/gold, normal = white, lethal = red
	if damage >= 50.0:
		label.add_theme_color_override("font_color", Color(1.0, 0.3, 0.1))
	elif is_crit:
		label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.1))
	else:
		label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))

	var font_size: int = FONT_SIZE_CRIT if is_crit else FONT_SIZE_NORMAL
	label.add_theme_font_size_override("font_size", font_size)

	set_process(true)


func deactivate() -> void:
	_active = false
	visible = false
	set_process(false)
	DamageNumberPool.return_number(self)


# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	set_process(false)
	visible = false


func _process(delta: float) -> void:
	if not _active:
		return

	_elapsed        += delta
	position        += _velocity * delta
	_velocity.y     = move_toward(_velocity.y, 0.0, 150.0 * delta)   # Decelerate rise

	var t: float        = _elapsed / LIFETIME
	label.modulate.a    = 1.0 - (t * t)   # Quadratic fade out
	label.scale         = Vector2.ONE * lerp(1.2, 0.85, t)

	if _elapsed >= LIFETIME:
		deactivate()
