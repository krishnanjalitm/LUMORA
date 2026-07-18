## WeaponBase — Abstract Weapon Component
##
## All 8 weapons extend this class.
## Attach as a child Node of PlayerController under a "WeaponSlot" node.
##
## Sub-classes override:
##   _fire_primary()      → implement primary attack
##   _fire_secondary()    → implement secondary attack
##   _fire_ultimate()     → implement ultimate ability
##   get_weapon_id()      → return LumoraConstants.WeaponID enum value
##   get_weapon_name()    → return display name string
##   get_element()        → return StatusEffect element
##
## PlayerController calls:
##   weapon.try_primary()   / weapon.try_secondary()  / weapon.try_ultimate()
##
## Ultimate energy fills from damage dealt + kills.

class_name WeaponBase
extends Node2D

# ── Signals ────────────────────────────────────────────────────────────────────

signal primary_fired
signal secondary_fired
signal ultimate_activated
signal ammo_changed(current: int, maximum: int)
signal reload_started(duration: float)
signal reload_finished
signal cooldown_changed(primary_ratio: float, secondary_ratio: float)

# ── Constants ──────────────────────────────────────────────────────────────────

const C := preload("res://scripts/utilities/LumoraConstants.gd")

## Attack type identifiers (for network & EventBus)
enum AttackType { PRIMARY, SECONDARY, ULTIMATE }

## Ultimate fills at this rate per damage point dealt
const ULTIMATE_ENERGY_PER_DAMAGE: float = 0.008
const ULTIMATE_ENERGY_PER_KILL:   float = 0.25

# ── Exports ────────────────────────────────────────────────────────────────────

## Override in sub-class or Inspector
@export var weapon_name:        String  = "Weapon"
@export var primary_cooldown:   float   = 0.25
@export var secondary_cooldown: float   = 1.0
@export var ultimate_cost:      float   = 1.0   # Full bar required
@export var max_ammo:           int     = -1     # -1 = unlimited
@export var reload_time:        float   = 1.5

# ── Node References ────────────────────────────────────────────────────────────

@onready var muzzle_point: Marker2D = $MuzzlePoint
@onready var anim_player:  AnimationPlayer = $AnimationPlayer
@onready var sfx_fire:     AudioStreamPlayer2D = $SFXFire
@onready var sfx_secondary:AudioStreamPlayer2D = $SFXSecondary
@onready var sfx_ultimate: AudioStreamPlayer2D = $SFXUltimate
@onready var vfx_muzzle:   GPUParticles2D = $MuzzleFlash

# ── State ──────────────────────────────────────────────────────────────────────

var _owner_controller:    PlayerController = null
var _primary_cooldown:    float = 0.0
var _secondary_cooldown:  float = 0.0
var _ultimate_energy:     float = 0.0   # 0.0–1.0
var _ammo:                int   = 0
var _is_reloading:        bool  = false
var _reload_timer:        float = 0.0
var _is_firing_ultimate:  bool  = false

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	_ammo = max_ammo
	_owner_controller = _find_owner_controller()
	_on_weapon_ready()


func _process(delta: float) -> void:
	# Tick cooldowns
	_primary_cooldown   = max(0.0, _primary_cooldown   - delta)
	_secondary_cooldown = max(0.0, _secondary_cooldown - delta)

	# Reload
	if _is_reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()

	_on_weapon_process(delta)

	# Emit cooldown ratios for HUD
	cooldown_changed.emit(
		_primary_cooldown   / primary_cooldown   if primary_cooldown   > 0.0 else 0.0,
		_secondary_cooldown / secondary_cooldown if secondary_cooldown > 0.0 else 0.0
	)


# ── Public API ─────────────────────────────────────────────────────────────────

## Attempt primary attack. Returns true if fired.
func try_primary() -> bool:
	if not _can_fire():
		return false
	if _primary_cooldown > 0.0:
		return false
	_primary_cooldown = primary_cooldown
	_consume_ammo()
	_fire_primary()
	vfx_muzzle.restart()
	anim_player.play("fire_primary")
	primary_fired.emit()
	_emit_fire_event(AttackType.PRIMARY)
	return true


## Attempt secondary attack. Returns true if fired.
func try_secondary() -> bool:
	if not _can_fire():
		return false
	if _secondary_cooldown > 0.0:
		return false
	_secondary_cooldown = secondary_cooldown
	_fire_secondary()
	anim_player.play("fire_secondary")
	secondary_fired.emit()
	_emit_fire_event(AttackType.SECONDARY)
	return true


## Attempt ultimate. Returns true if activated.
func try_ultimate() -> bool:
	if _ultimate_energy < ultimate_cost:
		return false
	if _is_firing_ultimate:
		return false
	_ultimate_energy = 0.0
	_is_firing_ultimate = true
	_fire_ultimate()
	anim_player.play("fire_ultimate")
	ultimate_activated.emit()
	EventBus.weapon_ultimate_activated.emit(_get_owner_id(), get_weapon_id())
	EventBus.sfx_play_requested.emit("sfx_ultimate_activate", _muzzle_pos())
	return true


## Add ultimate energy (called by HealthSystem on damage dealt or kill).
func add_ultimate_energy(amount: float) -> void:
	_ultimate_energy = min(1.0, _ultimate_energy + amount)
	EventBus.ultimate_energy_changed.emit(_get_owner_id(), get_weapon_id(), _ultimate_energy)
	if _ultimate_energy >= ultimate_cost:
		EventBus.ultimate_charged.emit(_get_owner_id(), get_weapon_name())


## Force-reset (respawn / match start).
func reset() -> void:
	_primary_cooldown   = 0.0
	_secondary_cooldown = 0.0
	_ultimate_energy    = 0.0
	_ammo               = max_ammo
	_is_reloading       = false
	_is_firing_ultimate = false
	_on_weapon_reset()


## Must return LumoraConstants.WeaponID int.
func get_weapon_id() -> int:
	return -1   # Override in sub-class


func get_weapon_name() -> String:
	return weapon_name


func get_element() -> int:
	return 0   # StatusEffect.Type — override in sub-class


func get_ultimate_energy() -> float:
	return _ultimate_energy


func is_ultimate_ready() -> bool:
	return _ultimate_energy >= ultimate_cost


# ── Virtual Methods (override in sub-class) ─────────────────────────────────

func _fire_primary() -> void:
	pass


func _fire_secondary() -> void:
	pass


func _fire_ultimate() -> void:
	pass


func _on_weapon_ready() -> void:
	pass


func _on_weapon_process(_delta: float) -> void:
	pass


func _on_weapon_reset() -> void:
	pass


# ── Protected Helpers ─────────────────────────────────────────────────────────

## Spawn a projectile using ProjectilePool.
func _spawn_projectile(config: Dictionary) -> Projectile:
	config["shooter_id"] = _get_owner_id()
	config["weapon_id"]  = get_weapon_id()
	var spawn_pos: Vector2 = _muzzle_pos()
	var p: Projectile      = ProjectilePool.fire(config, spawn_pos)

	EventBus.weapon_fired.emit(
		_get_owner_id(), get_weapon_id(), config.get("attack_type", AttackType.PRIMARY),
		spawn_pos, config.get("direction", Vector2.RIGHT)
	)
	return p


## Calculate aim direction from owner toward mouse or reticle.
func _aim_direction() -> Vector2:
	if _owner_controller == null or not _owner_controller.is_local_player:
		return Vector2(float(_owner_controller.get("_facing_direction") if _owner_controller else 1), 0.0)
	var mouse_world: Vector2 = _owner_controller.get_global_mouse_position()
	return (_muzzle_pos() - mouse_world).normalized() * -1.0


func _muzzle_pos() -> Vector2:
	if muzzle_point:
		return muzzle_point.global_position
	return global_position


func _get_owner_id() -> int:
	if _owner_controller:
		return _owner_controller.peer_id
	return -1


func _facing() -> int:
	if _owner_controller:
		return _owner_controller.get("_facing_direction") if _owner_controller.get("_facing_direction") else 1
	return 1


func _can_fire() -> bool:
	if _is_reloading:
		return false
	if _owner_controller and _owner_controller.get("_is_dashing"):
		return false   # Can't shoot while dashing
	return true


func _consume_ammo() -> void:
	if max_ammo <= 0:
		return
	_ammo -= 1
	ammo_changed.emit(_ammo, max_ammo)
	if _ammo <= 0:
		_start_reload()


func _start_reload() -> void:
	if _is_reloading:
		return
	_is_reloading = true
	_reload_timer = reload_time
	reload_started.emit(reload_time)
	anim_player.play("reload")


func _finish_reload() -> void:
	_ammo         = max_ammo
	_is_reloading = false
	reload_finished.emit()
	ammo_changed.emit(_ammo, max_ammo)


func _emit_fire_event(attack_type: int) -> void:
	EventBus.weapon_fired.emit(
		_get_owner_id(), get_weapon_id(), attack_type, _muzzle_pos(), _aim_direction()
	)


func _find_owner_controller() -> PlayerController:
	var p: Node = get_parent()
	while p != null:
		if p is PlayerController:
			return p as PlayerController
		p = p.get_parent()
	return null
