## MovingPlatform — Animated Kinematic Platform
##
## Moves between two or more waypoints on a configurable loop.
## Players standing on the platform inherit its offset automatically
## via the PlayerController.apply_platform_offset() call.
##
## Supported patterns:
##   LOOP    — reaches last waypoint then wraps back to first
##   PING_PONG — reverses direction at each end
##
## Usage:
##   1. Place MovingPlatform.tscn in your level.
##   2. Set waypoints[] to world positions.
##   3. Adjust speed and pattern in the Inspector.

class_name MovingPlatform
extends AnimatableBody2D

# ── Enums ──────────────────────────────────────────────────────────────────────

enum Pattern { LOOP, PING_PONG }

# ── Exports ────────────────────────────────────────────────────────────────────

## World-space waypoints.  First point is the start position.
@export var waypoints:    Array[Vector2] = []

## Movement speed in px/s.
@export var speed:        float = 90.0

## Wait time at each waypoint.
@export var wait_time:    float = 0.5

@export var pattern:      Pattern = Pattern.PING_PONG

## If true, platform starts moving on _ready.
@export var auto_start:   bool = true

# ── State ──────────────────────────────────────────────────────────────────────

var _wp_index:     int   = 0
var _direction:    int   = 1     # 1 = forward, -1 = backward (ping-pong)
var _wait_timer:   float = 0.0
var _is_waiting:   bool  = false
var _prev_pos:     Vector2 = Vector2.ZERO
var _is_running:   bool  = false

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	if waypoints.is_empty():
		push_warning("[MovingPlatform] No waypoints defined — platform won't move.")
		return

	# Snap to first waypoint
	global_position = waypoints[0]
	_prev_pos       = global_position
	_is_running     = auto_start


func _physics_process(delta: float) -> void:
	if not _is_running or waypoints.size() < 2:
		return

	_prev_pos = global_position

	if _is_waiting:
		_wait_timer -= delta
		if _wait_timer <= 0.0:
			_is_waiting = false
			_advance_waypoint()
		return

	var target: Vector2 = waypoints[_wp_index]
	var dist:   float   = global_position.distance_to(target)
	var step:   float   = speed * delta

	if step >= dist:
		# Arrived at waypoint
		global_position = target
		_is_waiting     = true
		_wait_timer     = wait_time
	else:
		global_position += (target - global_position).normalized() * step

	# Notify passengers of the movement delta
	var offset: Vector2 = global_position - _prev_pos
	if not offset.is_zero_approx():
		_push_passengers(offset)


# ── Waypoint Logic ─────────────────────────────────────────────────────────────

func _advance_waypoint() -> void:
	match pattern:
		Pattern.PING_PONG:
			_wp_index += _direction
			if _wp_index >= waypoints.size():
				_wp_index  = waypoints.size() - 2
				_direction = -1
			elif _wp_index < 0:
				_wp_index  = 1
				_direction = 1
		Pattern.LOOP:
			_wp_index = (_wp_index + 1) % waypoints.size()


# ── Passenger Management ───────────────────────────────────────────────────────

func _push_passengers(offset: Vector2) -> void:
	# Find all bodies riding this platform via get_slide_collision approach:
	# We check overlapping bodies on the "player" layer.
	for body in _get_riders():
		if body is PlayerController:
			(body as PlayerController).apply_platform_offset(offset)


func _get_riders() -> Array:
	# Detect riders: characters standing on the platform use move_and_slide,
	# so their last_slide_collision points to this body.
	# Simplest reliable method: check players in the scene tree.
	var riders: Array = []
	for player in get_tree().get_nodes_in_group("player"):
		if player is PlayerController:
			var pc := player as PlayerController
			# Check if player is directly above this platform
			if pc.is_on_floor() and _is_player_above(pc):
				riders.append(pc)
	return riders


func _is_player_above(pc: PlayerController) -> bool:
	# Simple AABB check: player's feet are within platform bounds
	var platform_rect: Rect2 = _get_platform_aabb()
	var feet_y:        float  = pc.global_position.y
	var feet_x:        float  = pc.global_position.x
	return (
		feet_y >= platform_rect.position.y - 4.0 and
		feet_y <= platform_rect.end.y + 4.0 and
		feet_x >= platform_rect.position.x and
		feet_x <= platform_rect.end.x
	)


func _get_platform_aabb() -> Rect2:
	var shape: CollisionShape2D = $CollisionShape2D
	if shape == null or shape.shape == null:
		return Rect2(global_position - Vector2(40, 8), Vector2(80, 16))
	var extents: Vector2 = (shape.shape as RectangleShape2D).size * 0.5
	return Rect2(global_position - extents, extents * 2.0)


# ── Public API ─────────────────────────────────────────────────────────────────

func start() -> void:
	_is_running = true


func stop() -> void:
	_is_running = false
