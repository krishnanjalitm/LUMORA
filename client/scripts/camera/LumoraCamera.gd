## LumoraCamera — Spring-Damper Follow Camera
##
## Smooth cinematic camera with:
##   - Spring-damper interpolation (no Godot Lerp stutter)
##   - Look-ahead based on player velocity
##   - Screen shake (trauma → shake magnitude)
##   - Dead zone before following begins
##   - Edge clamping to map bounds

class_name LumoraCamera
extends Camera2D

# ── Constants ──────────────────────────────────────────────────────────────────

const MU := preload("res://scripts/utilities/MathUtils.gd")

## Camera stiffness (higher = snappier follow).
const STIFFNESS:       float = 120.0

## How far ahead of the player the camera looks, based on velocity.
const LOOK_AHEAD_MAX:  float = 80.0
const LOOK_AHEAD_VEL:  float = 300.0   # Velocity at which max look-ahead is reached

## Screen shake
const SHAKE_DECAY:     float = 5.0     # How fast trauma decays per second

## Dead zone radius in world pixels before the camera chases the target.
const DEAD_ZONE_RADIUS: float = 12.0

# ── Exports ────────────────────────────────────────────────────────────────────

## Optional: clamp camera within this rect (set to empty Rect2 to disable).
@export var map_bounds:     Rect2   = Rect2()
@export var enable_shake:   bool    = true
@export var enable_lookahead: bool  = true

# ── State ──────────────────────────────────────────────────────────────────────

var _target:            Node2D   = null
var _cam_vel:           Vector2  = Vector2.ZERO
var _trauma:            float    = 0.0    # 0–1 shake intensity
var _shake_offset:      Vector2  = Vector2.ZERO
var _noise_sample:      float    = 0.0

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	# Disable Godot's built-in drag (we manage it manually)
	drag_horizontal_enabled = false
	drag_vertical_enabled   = false
	position_smoothing_enabled = false


func _physics_process(delta: float) -> void:
	if _target == null:
		return

	_update_follow(delta)
	_update_shake(delta)
	_apply_bounds()


# ── Public API ─────────────────────────────────────────────────────────────────

## Assign a target node for the camera to follow.
func set_target(node: Node2D) -> void:
	_target = node


## Add trauma (0–1). Values are additive and clamped to 1.
func add_trauma(amount: float) -> void:
	if not enable_shake:
		return
	_trauma = clamp(_trauma + amount, 0.0, 1.0)


## Instant snap to target (use on spawn to avoid sweep from origin).
func snap_to_target() -> void:
	if _target:
		global_position = _desired_position()
		_cam_vel        = Vector2.ZERO


# ── Private ────────────────────────────────────────────────────────────────────

func _update_follow(delta: float) -> void:
	var desired: Vector2 = _desired_position()
	var dist:    float   = global_position.distance_to(desired)

	if dist < DEAD_ZONE_RADIUS:
		return

	var result: Array = MU.spring_damp_v2(
		global_position, desired, _cam_vel, STIFFNESS, delta
	)
	global_position = result[0]
	_cam_vel        = result[1]


func _desired_position() -> Vector2:
	var base: Vector2 = _target.global_position

	if enable_lookahead and _target is CharacterBody2D:
		var vel:       Vector2 = (_target as CharacterBody2D).velocity
		var look_x:    float   = clamp(vel.x / LOOK_AHEAD_VEL, -1.0, 1.0) * LOOK_AHEAD_MAX
		var look_y:    float   = clamp(vel.y / LOOK_AHEAD_VEL, -0.5, 0.5) * LOOK_AHEAD_MAX * 0.4
		base += Vector2(look_x, look_y)

	return base


func _update_shake(delta: float) -> void:
	if _trauma <= 0.0:
		offset = Vector2.ZERO
		return

	_trauma     = max(0.0, _trauma - SHAKE_DECAY * delta)
	var mag:    float   = _trauma * _trauma   # Quadratic for nicer feel
	_noise_sample       += delta * 40.0

	offset = Vector2(
		sin(_noise_sample * 1.7)  * 18.0 * mag,
		sin(_noise_sample * 2.3)  * 12.0 * mag
	)


func _apply_bounds() -> void:
	if map_bounds == Rect2():
		return   # Disabled

	var half: Vector2 = Vector2(
		get_viewport_rect().size.x * 0.5 / zoom.x,
		get_viewport_rect().size.y * 0.5 / zoom.y
	)
	global_position.x = clamp(global_position.x, map_bounds.position.x + half.x, map_bounds.end.x - half.x)
	global_position.y = clamp(global_position.y, map_bounds.position.y + half.y, map_bounds.end.y - half.y)
