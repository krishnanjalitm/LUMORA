## PlayerController — Core Character Controller
##
## The heart of LUMORA's movement system.
## Phase 2: walk, sprint, jump, double jump, wall jump, wall slide,
##           air dash, ground dash, jetpack, grappling hook, air control,
##           and momentum physics.
## Phase 3: HealthSystem, StatusEffectManager, WeaponSlot integration.
##           Combat input (fire_primary, fire_secondary, ultimate) routed
##           to WeaponSlot every physics frame.
##
## Architecture:
##   - CharacterBody2D subclass
##   - Movement and combat split into sub-systems
##   - All constants sourced from LumoraConstants
##   - Communicates via EventBus signals only
##
## Usage:
##   Attach to a CharacterBody2D node named "Player".
##   Set peer_id before the node enters the scene tree for multiplayer routing.

class_name PlayerController
extends CharacterBody2D

# ── Constants ──────────────────────────────────────────────────────────────────

const C := preload("res://scripts/utilities/LumoraConstants.gd")

## Jetpack
const JETPACK_THRUST:       float = -600.0   # Upward force per second
const JETPACK_MAX_TIME:     float = 2.5       # Total fuel in seconds
const JETPACK_RECHARGE_RATE:float = 0.6       # Fuel/s when grounded
const JETPACK_DRAIN_RATE:   float = 1.0       # Fuel/s when active

## Grappling hook
const GRAPPLE_SPEED:        float = 900.0     # Hook projectile speed
const GRAPPLE_PULL_FORCE:   float = 1200.0    # Pull acceleration
const GRAPPLE_MAX_DIST:     float = 600.0     # Maximum reach
const GRAPPLE_BREAK_DIST:   float = 40.0      # Auto-release distance to anchor

## Wall mechanics
const WALL_JUMP_PUSH:       float = 300.0     # Horizontal push from wall
const WALL_SLIDE_GRAVITY:   float = 100.0     # Slow descent while sliding

## Air dash
const AIR_DASH_SPEED:       float = 800.0
const AIR_DASH_DURATION:    float = 0.14
const AIR_DASH_COOLDOWN:    float = 0.8

## Landing
const LAND_SQUASH_SCALE:    Vector2 = Vector2(1.3, 0.7)
const LAND_SQUASH_TIME:     float   = 0.06
const LAND_RECOVER_TIME:    float   = 0.12
const LAND_HARD_THRESHOLD:  float   = 600.0   # Fall speed that triggers hard landing

## Physics
const GROUND_DECEL:         float = 1600.0    # px/s² deceleration on ground
const AIR_DECEL:            float = 400.0     # px/s² deceleration in air
const MAX_FALL_SPEED:       float = 1800.0
const SPRINT_ACCELERATION:  float = 900.0

# ── Exports ────────────────────────────────────────────────────────────────────

## Multiplayer peer ID.  -1 = not yet assigned.
@export var peer_id: int = -1

## True for locally controlled character, false for remote replica.
@export var is_local_player: bool = true

# ── Node References ────────────────────────────────────────────────────────────

@onready var animator:            PlayerAnimator     = $PlayerAnimator
@onready var grapple_hook:        GrappleHook        = $GrappleHook
@onready var jetpack_system:      JetpackSystem      = $JetpackSystem
@onready var sprite:              Node2D             = $Visuals
@onready var collision_shape:     CollisionShape2D   = $CollisionShape2D
@onready var wall_ray_left:       RayCast2D          = $RayLeft
@onready var wall_ray_right:      RayCast2D          = $RayRight
@onready var ceiling_ray:         RayCast2D          = $RayCeiling

## Phase 3 combat components
@onready var health_system:       HealthSystem       = $HealthSystem
@onready var status_effects:      StatusEffectManager = $StatusEffectManager
@onready var weapon_slot:         WeaponSlot         = $WeaponSlot

# ── State Tracking ─────────────────────────────────────────────────────────────

## Core flags
var _is_grounded:       bool  = false
var _was_grounded:      bool  = false
var _is_on_wall:        bool  = false
var _wall_normal:       Vector2 = Vector2.ZERO
var _is_wall_sliding:   bool  = false
var _facing_direction:  int   = 1      # 1 = right, -1 = left

## Jump
var _jump_count:        int   = 0
var _coyote_timer:      float = 0.0
var _jump_buffer_timer: float = 0.0
var _was_jump_pressed:  bool  = false

## Dash
var _is_dashing:        bool  = false
var _dash_timer:        float = 0.0
var _dash_cooldown:     float = 0.0
var _air_dashed:        bool  = false   # Consumed per airtime

## Landing
var _last_y_velocity:   float = 0.0
var _land_squash_timer: float = 0.0
var _is_hard_landing:   bool  = false

## Sprint
var _is_sprinting:      bool  = false

## Input snapshot (populated each frame)
var _input: Dictionary = {
	"left":      false, "right":      false,
	"jump":      false, "dash":       false,
	"sprint":    false, "grapple":    false,
	"jetpack":   false,
	"fire_pri":  false, "fire_sec":   false,
	"fire_ult":  false,
}

## Starting weapon (set before _ready or via inspector)
@export var default_weapon_id: int = 0   # EnergyRifle

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	add_to_group(C.TAG_PLAYER)
	_configure_wall_rays()
	_setup_combat()


func _physics_process(delta: float) -> void:
	if not is_local_player:
		return   # Remote players are driven by network snapshots

	_collect_input()
	_update_timers(delta)
	_update_state_flags()

	# ── Movement (Phase 2) ───────────────────────────────────────────────────
	_process_grapple(delta)

	if not grapple_hook.is_pulling:
		_process_dash(delta)

	# Apply speed modifier from StatusEffectManager (slow/freeze)
	var speed_mult: float = 1.0
	if status_effects != null:
		speed_mult = status_effects.speed_multiplier
		if status_effects.is_immobilized:
			velocity.x = move_toward(velocity.x, 0.0, 2000.0 * delta)

	if not _is_dashing:
		_apply_gravity(delta)
		_process_horizontal(delta)
		_process_jump()
		_process_wall_slide(delta)
		jetpack_system.process_jetpack(_input.jetpack, _is_grounded, delta)
		if jetpack_system.is_active:
			velocity.y += JETPACK_THRUST * delta

	_clamp_velocity()
	move_and_slide()
	_post_move_update(delta)
	_update_animator()

	# ── Combat (Phase 3) ─────────────────────────────────────────────────────
	if weapon_slot != null:
		weapon_slot.process_weapons(_input.fire_pri, _input.fire_sec, _input.fire_ult)


# ── Input ──────────────────────────────────────────────────────────────────────

func _collect_input() -> void:
	if not is_local_player:
		return
	_input.left      = Input.is_action_pressed("move_left")
	_input.right     = Input.is_action_pressed("move_right")
	_input.jump      = Input.is_action_just_pressed("jump")
	_input.dash      = Input.is_action_just_pressed("dash")
	_input.sprint    = Input.is_action_pressed("sprint")
	_input.grapple   = Input.is_action_just_pressed("grapple")
	_input.jetpack   = Input.is_action_pressed("jump") and not _is_grounded
	# Combat — respect StatusEffectManager immobilize for firing
	var can_act: bool = not (status_effects != null and status_effects.is_immobilized)
	_input.fire_pri  = Input.is_action_just_pressed("fire_primary")  and can_act
	_input.fire_sec  = Input.is_action_just_pressed("fire_secondary") and can_act
	_input.fire_ult  = Input.is_action_just_pressed("ultimate")       and can_act


## Called by NetworkManager to inject remote input.
func inject_remote_input(input_dict: Dictionary) -> void:
	_input = input_dict


# ── Timer Updates ──────────────────────────────────────────────────────────────

func _update_timers(delta: float) -> void:
	# Coyote time: grace window after walking off a ledge
	if _was_grounded and not _is_grounded:
		_coyote_timer = C.COYOTE_TIME

	if _coyote_timer > 0.0:
		_coyote_timer -= delta

	# Jump buffer: pre-press forgiveness
	if _input.jump:
		_jump_buffer_timer = C.JUMP_BUFFER
	elif _jump_buffer_timer > 0.0:
		_jump_buffer_timer -= delta

	# Dash timers
	if _dash_timer > 0.0:
		_dash_timer -= delta
	if _dash_cooldown > 0.0:
		_dash_cooldown -= delta

	# Land squash timer
	if _land_squash_timer > 0.0:
		_land_squash_timer -= delta


# ── State Flags ────────────────────────────────────────────────────────────────

func _update_state_flags() -> void:
	_was_grounded = _is_grounded
	_is_grounded  = is_on_floor()

	# Wall detection via raycasts (more reliable than is_on_wall for wall jump)
	_is_on_wall   = wall_ray_left.is_colliding() or wall_ray_right.is_colliding()
	if wall_ray_left.is_colliding():
		_wall_normal = Vector2.RIGHT
	elif wall_ray_right.is_colliding():
		_wall_normal = Vector2.LEFT
	else:
		_wall_normal = Vector2.ZERO

	# Reset jump count on landing
	if _is_grounded and not _was_grounded:
		_jump_count  = 0
		_air_dashed  = false
		_on_landed()

	# Reset air dash if grounded
	if _is_grounded:
		_air_dashed = false


# ── Gravity ────────────────────────────────────────────────────────────────────

func _apply_gravity(delta: float) -> void:
	if _is_grounded:
		return

	_last_y_velocity = velocity.y

	if _is_wall_sliding:
		# Slow fall while on a wall
		velocity.y = move_toward(velocity.y, WALL_SLIDE_GRAVITY, C.GRAVITY * delta)
	else:
		velocity.y += C.GRAVITY * delta


# ── Horizontal Movement ────────────────────────────────────────────────────────

func _process_horizontal(delta: float) -> void:
	var h_dir: int = 0
	if _input.right: h_dir += 1
	if _input.left:  h_dir -= 1

	if h_dir != 0:
		_facing_direction = h_dir

	_is_sprinting = _input.sprint and _is_grounded and h_dir != 0

	var target_speed: float
	if _is_grounded:
		target_speed = C.SPRINT_SPEED if _is_sprinting else C.WALK_SPEED
	else:
		target_speed = C.AIR_SPEED

	if h_dir != 0:
		# Accelerate toward target
		var accel: float = SPRINT_ACCELERATION if _is_sprinting else C.GRAVITY
		velocity.x = move_toward(velocity.x, target_speed * h_dir, accel * delta)
	else:
		# Decelerate
		var decel: float = GROUND_DECEL if _is_grounded else AIR_DECEL
		velocity.x = move_toward(velocity.x, 0.0, decel * delta)


# ── Jump ───────────────────────────────────────────────────────────────────────

func _process_jump() -> void:
	var can_coyote: bool  = _coyote_timer > 0.0 and not _is_grounded
	var buffered:   bool  = _jump_buffer_timer > 0.0
	var want_jump:  bool  = _input.jump or buffered

	if not want_jump:
		return

	# ── Wall jump ──
	if _is_on_wall and not _is_grounded:
		_execute_wall_jump()
		_jump_buffer_timer = 0.0
		return

	# ── Normal / coyote jump ──
	if (_is_grounded or can_coyote) and _jump_count == 0:
		_execute_jump(C.JUMP_VELOCITY)
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
		return

	# ── Double jump ──
	if _jump_count == 1 and not _is_grounded and not _is_wall_sliding:
		_execute_jump(C.DOUBLE_JUMP_VELOCITY)
		_jump_buffer_timer = 0.0
		EventBus.ability_activated.emit(peer_id, "double_jump")
		return


func _execute_jump(jump_vel: float) -> void:
	velocity.y = jump_vel
	_jump_count += 1
	animator.play_jump()


func _execute_wall_jump() -> void:
	# Push away from wall and upward
	velocity.x = _wall_normal.x * WALL_JUMP_PUSH
	velocity.y = C.WALL_JUMP_VELOCITY.y
	_jump_count = 1      # One double-jump still available after wall jump
	_is_wall_sliding = false
	animator.play_wall_jump()
	EventBus.ability_activated.emit(peer_id, "wall_jump")


# ── Wall Slide ─────────────────────────────────────────────────────────────────

func _process_wall_slide(_delta: float) -> void:
	# Wall slide: touching wall, airborne, pressing into the wall, falling
	var pressing_into_wall: bool = (
		(_input.right and wall_ray_right.is_colliding()) or
		(_input.left  and wall_ray_left.is_colliding())
	)
	_is_wall_sliding = (
		_is_on_wall and
		not _is_grounded and
		pressing_into_wall and
		velocity.y > 0.0
	)

	if _is_wall_sliding:
		_jump_count  = 0   # Reset so wall jump is always available


# ── Dash ───────────────────────────────────────────────────────────────────────

func _process_dash(delta: float) -> void:
	# Handle active dash
	if _is_dashing:
		if _dash_timer <= 0.0:
			_is_dashing = false
			velocity.y  = 0.0 if velocity.y < 0.0 else velocity.y  # Preserve downward momentum
		return   # Skip normal movement while dashing

	# Trigger dash
	if _input.dash and _dash_cooldown <= 0.0:
		if _is_grounded:
			_start_ground_dash()
		elif not _air_dashed:
			_start_air_dash()


func _start_ground_dash() -> void:
	var dir: float = float(_facing_direction)
	velocity.x     = dir * C.DASH_SPEED
	velocity.y     = 0.0
	_is_dashing    = true
	_dash_timer    = C.DASH_DURATION
	_dash_cooldown = C.DASH_COOLDOWN
	animator.play_dash()
	EventBus.ability_activated.emit(peer_id, "ground_dash")


func _start_air_dash() -> void:
	var dir: float = float(_facing_direction)
	velocity.x     = dir * AIR_DASH_SPEED
	velocity.y     = 0.0
	_is_dashing    = true
	_dash_timer    = AIR_DASH_DURATION
	_dash_cooldown = AIR_DASH_COOLDOWN
	_air_dashed    = true
	animator.play_dash()
	EventBus.ability_activated.emit(peer_id, "air_dash")


# ── Grapple Hook ───────────────────────────────────────────────────────────────

func _process_grapple(_delta: float) -> void:
	if _input.grapple:
		grapple_hook.fire(get_global_mouse_position())

	if grapple_hook.is_pulling:
		var to_anchor: Vector2 = grapple_hook.anchor_point - global_position
		if to_anchor.length() <= GRAPPLE_BREAK_DIST:
			grapple_hook.release()
		else:
			velocity += to_anchor.normalized() * GRAPPLE_PULL_FORCE * get_physics_process_delta_time()
			_jump_count = 0   # Allow a jump after releasing grapple


# ── Velocity Clamp ─────────────────────────────────────────────────────────────

func _clamp_velocity() -> void:
	velocity.y = clamp(velocity.y, -3000.0, MAX_FALL_SPEED)


# ── Post-Move ──────────────────────────────────────────────────────────────────

func _post_move_update(delta: float) -> void:
	# Flip sprite to face direction
	sprite.scale.x = float(_facing_direction)

	# Squash & stretch on land
	if _land_squash_timer > 0.0:
		var t: float     = _land_squash_timer / (LAND_SQUASH_TIME + LAND_RECOVER_TIME)
		sprite.scale.y   = lerp(1.0, LAND_SQUASH_SCALE.y, t)
		sprite.scale.x   = float(_facing_direction) * lerp(1.0, LAND_SQUASH_SCALE.x, t)
	else:
		sprite.scale.y = lerp(sprite.scale.y, 1.0, 10.0 * delta)


# ── Landing Callback ───────────────────────────────────────────────────────────

func _on_landed() -> void:
	var fall_speed: float = abs(_last_y_velocity)
	_land_squash_timer    = LAND_SQUASH_TIME + LAND_RECOVER_TIME
	_is_hard_landing      = fall_speed >= LAND_HARD_THRESHOLD

	animator.play_land(_is_hard_landing)

	if _is_hard_landing:
		EventBus.sfx_play_requested.emit("land_hard", global_position)
	else:
		EventBus.sfx_play_requested.emit("land_soft", global_position)


# ── Animator Update ────────────────────────────────────────────────────────────

func _update_animator() -> void:
	if _is_dashing:
		return   # Dash animation managed by play_dash()

	if _is_wall_sliding:
		animator.play_wall_slide()
		return

	if not _is_grounded:
		if velocity.y < 0:
			animator.play_in_air_rise()
		else:
			animator.play_in_air_fall()
		return

	if jetpack_system.is_active:
		animator.play_jetpack()
		return

	var h_dir: int = int(_input.right) - int(_input.left)
	if h_dir != 0:
		if _is_sprinting:
			animator.play_sprint()
		else:
			animator.play_run()
	else:
		animator.play_idle()


# ── Ray Configuration ──────────────────────────────────────────────────────────

func _configure_wall_rays() -> void:
	wall_ray_left.target_position  = Vector2(-22.0, 0.0)
	wall_ray_right.target_position = Vector2(22.0, 0.0)
	ceiling_ray.target_position    = Vector2(0.0, -44.0)


# ── Combat Setup ──────────────────────────────────────────────────────────────

func _setup_combat() -> void:
	# Equip default weapon
	if weapon_slot != null:
		weapon_slot.equip_weapon(default_weapon_id)

	# Wire HealthSystem death callback
	if health_system != null:
		health_system.died.connect(_on_died)
		health_system.respawned.connect(_on_respawned)
		health_system._owner_id = peer_id


func _on_died(killer_id: int, weapon_id: int) -> void:
	animator.play_idle()   # Collapse — full death anim in Phase 7
	EventBus.player_died.emit(peer_id, killer_id, str(weapon_id))


func _on_respawned() -> void:
	if weapon_slot:
		weapon_slot.reset()
	if status_effects:
		status_effects.clear_all()

# ── Public API ────────────────────────────────────────────────────────────────

## Called by BouncePad to launch the player.
func apply_bounce(impulse: Vector2) -> void:
	velocity      = impulse
	_jump_count   = 0
	_air_dashed   = false
	EventBus.sfx_play_requested.emit("bounce_pad", global_position)
	animator.play_in_air_rise()


## Called by MovingPlatform to offset position.
func apply_platform_offset(offset: Vector2) -> void:
	global_position += offset


## Returns a snapshot dict for network replication.
func get_state_snapshot() -> Dictionary:
	return {
		"pos":        global_position,
		"vel":        velocity,
		"facing":     _facing_direction,
		"grounded":   _is_grounded,
		"wall_slide": _is_wall_sliding,
		"dashing":    _is_dashing,
		"hp":         health_system.hp if health_system else 100.0,
		"weapon_id":  weapon_slot.get_weapon_id() if weapon_slot else 0,
	}


## Apply a network snapshot (remote players).
func apply_state_snapshot(snap: Dictionary) -> void:
	global_position   = snap.pos
	velocity          = snap.vel
	_facing_direction = snap.facing


## Simulate one physics tick using the current _input dict.
## Used by ServerReconciliation to re-run missed frames during reconciliation.
func simulate_tick(dt: float) -> void:
	_update_timers(dt)
	_update_state_flags()
	_apply_gravity(dt)
	_process_horizontal(dt)
	_process_jump()
	_process_wall_slide(dt)
	_clamp_velocity()
	move_and_slide()
	_post_move_update(dt)


## Return a copy of the current unprocessed input dict.
## Called by ClientPrediction each tick to encode and store.
func get_current_input() -> Dictionary:
	return _input.duplicate()
