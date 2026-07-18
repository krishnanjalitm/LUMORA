## Projectile — Pooled 2D Projectile
##
## Handles movement, collision detection, VFX, and damage-on-hit.
## Always retrieved from ProjectilePool — never instantiated directly.
##
## Lifecycle:
##   1. ProjectilePool.get_projectile(config) sets up and activates it
##   2. Projectile moves via Area2D overlaps each frame
##   3. On hit or lifetime expiry → release() back to pool
##
## config dict keys (all set by WeaponBase before firing):
##   shooter_id     : int
##   weapon_id      : int         (LumoraConstants.WeaponID)
##   damage         : float
##   speed          : float
##   direction      : Vector2     (normalized)
##   lifetime       : float       (seconds)
##   pierce_count   : int         (0 = no pierce; >0 = hits that many targets)
##   gravity_scale  : float       (0 = no gravity, 1 = full)
##   explosion_radius: float      (0 = no explosion)
##   element        : int         (StatusEffect element)
##   status_type    : int         (-1 = none)
##   status_duration: float
##   status_magnitude: float
##   vfx_color      : Color
##   sfx_hit        : String
##   can_crit       : bool

class_name Projectile
extends Area2D

# ── Constants ──────────────────────────────────────────────────────────────────

const C := preload("res://scripts/utilities/LumoraConstants.gd")

# ── Node References ────────────────────────────────────────────────────────────

@onready var sprite:       Sprite2D        = $Sprite2D
@onready var trail:        GPUParticles2D  = $Trail
@onready var hit_particles:GPUParticles2D  = $HitParticles
@onready var light:        PointLight2D    = $PointLight2D
@onready var col_shape:    CollisionShape2D = $CollisionShape2D

# ── State ──────────────────────────────────────────────────────────────────────

var _active:           bool    = false
var _config:           Dictionary = {}
var _velocity:         Vector2 = Vector2.ZERO
var _lifetime:         float   = 0.0
var _pierce_remaining: int     = 0
var _hits:             Array[int] = []   # Peer IDs already hit (for pierce logic)

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	set_process(false)
	set_physics_process(false)
	visible = false


func _physics_process(delta: float) -> void:
	if not _active:
		return

	# Apply gravity scale
	_velocity.y += C.GRAVITY * _config.get("gravity_scale", 0.0) * delta

	# Move
	global_position += _velocity * delta

	# Rotate to face direction of travel
	if _velocity.length_squared() > 1.0:
		rotation = _velocity.angle()

	# Lifetime check
	_lifetime -= delta
	if _lifetime <= 0.0:
		_on_lifetime_expired()


# ── Pool Interface ─────────────────────────────────────────────────────────────

## Activate this projectile from the pool with a config dict.
func activate(config: Dictionary, spawn_pos: Vector2) -> void:
	_config           = config
	global_position   = spawn_pos
	_velocity         = config.get("direction", Vector2.RIGHT) * config.get("speed", 400.0)
	_lifetime         = config.get("lifetime", 3.0)
	_pierce_remaining = config.get("pierce_count", 0)
	_hits.clear()

	var col: Color    = config.get("vfx_color", Color.WHITE)
	sprite.modulate   = col
	trail.modulate    = col
	light.color       = col
	light.enabled     = true

	_active = true
	visible = true
	set_physics_process(true)
	trail.emitting = true


## Return this projectile to the pool.
func release() -> void:
	if not _active:
		return
	_active = false
	visible = false
	trail.emitting = false
	light.enabled  = false
	set_physics_process(false)
	ProjectilePool.return_projectile(self)


# ── Collision ──────────────────────────────────────────────────────────────────

func _on_body_entered(body: Node) -> void:
	if not _active:
		return
	# Hit world geometry
	if body is StaticBody2D or body is TileMap:
		_spawn_hit_vfx(global_position)
		if _config.get("explosion_radius", 0.0) > 0.0:
			_do_explosion()
		release()


func _on_area_entered(area: Area2D) -> void:
	if not _active:
		return
	# Hurtbox of a player
	if not area.is_in_group("hurtbox"):
		return
	var target: Node = area.get_parent()
	if not (target is PlayerController):
		return

	var target_pc := target as PlayerController
	var target_id: int = target_pc.peer_id

	# Don't hit shooter or already-hit targets
	if target_id == _config.get("shooter_id", -1):
		return
	if _hits.has(target_id):
		return
	_hits.append(target_id)

	_deal_damage_to(target_pc)
	_spawn_hit_vfx(global_position)

	# Apply status effect
	var status_type: int = _config.get("status_type", -1)
	if status_type >= 0:
		var sem: StatusEffectManager = target_pc.get_node_or_null("StatusEffectManager")
		if sem:
			var se := StatusEffect.new(
				status_type,
				_config.get("status_duration",  1.5),
				_config.get("status_magnitude", 5.0),
				_config.get("shooter_id",       -1)
			)
			sem.apply(se)

	EventBus.weapon_hit.emit(
		_config.get("shooter_id", -1),
		target_id,
		_config.get("weapon_id", -1),
		_config.get("damage", 10.0),
		global_position
	)

	if _pierce_remaining > 0:
		_pierce_remaining -= 1
	else:
		if _config.get("explosion_radius", 0.0) > 0.0:
			_do_explosion()
		release()


# ── Damage ─────────────────────────────────────────────────────────────────────

func _deal_damage_to(target_pc: PlayerController) -> void:
	var hs: HealthSystem = target_pc.get_node_or_null("HealthSystem")
	if hs == null:
		return
	var dmg: float = _config.get("damage", 10.0)
	var can_crit:bool = _config.get("can_crit", true)
	hs.take_damage(dmg, _config.get("shooter_id", -1), _config.get("weapon_id", -1),
		global_position, can_crit)


# ── VFX ────────────────────────────────────────────────────────────────────────

func _spawn_hit_vfx(pos: Vector2) -> void:
	hit_particles.global_position = pos
	hit_particles.restart()
	var sfx: String = _config.get("sfx_hit", "sfx_hit_generic")
	EventBus.sfx_play_requested.emit(sfx, pos)


func _do_explosion() -> void:
	var radius: float = _config.get("explosion_radius", 80.0)
	var pos:    Vector2 = global_position
	# Find all players in radius
	for player in get_tree().get_nodes_in_group(C.TAG_PLAYER):
		if player is PlayerController:
			var pc := player as PlayerController
			var dist: float = pc.global_position.distance_to(pos)
			if dist <= radius:
				var falloff: float = 1.0 - (dist / radius)
				var dmg: float     = _config.get("damage", 10.0) * falloff
				var hs: HealthSystem = pc.get_node_or_null("HealthSystem")
				if hs:
					hs.take_damage(dmg, _config.get("shooter_id", -1),
						_config.get("weapon_id", -1), pos, false)
				# Knockback from center
				var kb: Vector2 = (pc.global_position - pos).normalized() * 300.0 * falloff
				pc.velocity += kb
	EventBus.sfx_play_requested.emit("sfx_explosion", pos)


func _on_lifetime_expired() -> void:
	if _config.get("explosion_radius", 0.0) > 0.0:
		_do_explosion()
	release()
