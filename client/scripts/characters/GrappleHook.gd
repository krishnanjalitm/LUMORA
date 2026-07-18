## GrappleHook — Grappling Hook System
##
## Fires a hook projectile towards a target point.
## When the hook hits a valid surface the player is pulled toward it.
##
## Integration:
##   PlayerController calls fire() and reads is_pulling each frame.
##   Velocity modification is applied in PlayerController.
##
## Visual:
##   A Line2D ($RopeLine) renders the rope from player to anchor.

class_name GrappleHook
extends Node2D

# ── Signals ────────────────────────────────────────────────────────────────────

signal hook_attached(anchor: Vector2)
signal hook_released

# ── Constants ──────────────────────────────────────────────────────────────────

const HOOK_SPEED:    float = 900.0
const MAX_DISTANCE:  float = 600.0
const PULL_FORCE:    float = 1200.0

## Layers the hook can attach to (world + platform)
const HOOKABLE_MASK: int = 0b000001   # layer_1 = world

# ── State ──────────────────────────────────────────────────────────────────────

var is_pulling:   bool    = false
var anchor_point: Vector2 = Vector2.ZERO

var _hook_active:  bool    = false
var _hook_pos:     Vector2 = Vector2.ZERO
var _hook_dir:     Vector2 = Vector2.ZERO
var _hook_dist:    float   = 0.0

# ── Node References ────────────────────────────────────────────────────────────

@onready var rope_line:      Line2D        = $RopeLine
@onready var hook_sprite:    Sprite2D      = $HookSprite
@onready var hit_particles:  GPUParticles2D = $HitParticles
@onready var ray:            RayCast2D     = $RayCast2D

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	rope_line.visible    = false
	hook_sprite.visible  = false
	ray.collision_mask   = HOOKABLE_MASK
	ray.enabled          = false


func _physics_process(delta: float) -> void:
	if _hook_active and not is_pulling:
		_advance_hook(delta)
	_draw_rope()


# ── Public API ─────────────────────────────────────────────────────────────────

## Fire the hook toward target_world_pos.
## If a hook is already in flight or attached, it is first released.
func fire(target_world_pos: Vector2) -> void:
	release()

	var origin: Vector2 = global_position
	var to:     Vector2 = target_world_pos - origin
	if to.length() < 1.0:
		return

	_hook_dir    = to.normalized()
	_hook_pos    = origin
	_hook_dist   = 0.0
	_hook_active = true

	hook_sprite.global_position = _hook_pos
	hook_sprite.visible         = true
	rope_line.visible           = true


## Release the hook and stop pulling.
func release() -> void:
	_hook_active = false
	is_pulling   = false
	rope_line.visible   = false
	hook_sprite.visible = false
	ray.enabled         = false
	hook_released.emit()


# ── Private ────────────────────────────────────────────────────────────────────

func _advance_hook(delta: float) -> void:
	var step: float = HOOK_SPEED * delta
	_hook_dist += step
	_hook_pos  += _hook_dir * step

	hook_sprite.global_position = _hook_pos
	hook_sprite.rotation        = _hook_dir.angle()

	# Check if we've exceeded max range
	if _hook_dist >= MAX_DISTANCE:
		release()
		return

	# Surface detection: cast a tiny ray in hook direction each frame
	ray.global_position = _hook_pos
	ray.target_position = _hook_dir * 8.0
	ray.force_raycast_update()
	if ray.is_colliding():
		_attach_hook(ray.get_collision_point())


func _attach_hook(hit_point: Vector2) -> void:
	anchor_point = hit_point
	is_pulling   = true
	_hook_active = false

	hook_sprite.global_position = anchor_point
	hit_particles.global_position = anchor_point
	hit_particles.restart()

	hook_attached.emit(anchor_point)


func _draw_rope() -> void:
	if not rope_line.visible:
		return
	rope_line.clear_points()
	rope_line.add_point(Vector2.ZERO)   # Local origin (0,0 = player pivot)

	var end_world: Vector2 = anchor_point if is_pulling else _hook_pos
	rope_line.add_point(to_local(end_world))
