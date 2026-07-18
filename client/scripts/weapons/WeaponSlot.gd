## WeaponSlot — Manages the equipped weapon on a PlayerController
##
## Responsibilities:
##   - Hold a reference to the active WeaponBase node
##   - Route fire_primary / fire_secondary / fire_ultimate calls from input
##   - Handle weapon switching (by index or weapon ID)
##   - Propagate ultimate energy from kills/damage dealt
##
## Attach as a child of PlayerController.
## Input is read from the same _input dict the controller populates.

class_name WeaponSlot
extends Node

# ── Signals ────────────────────────────────────────────────────────────────────

signal weapon_equipped(weapon: WeaponBase)

# ── Constants ──────────────────────────────────────────────────────────────────

## Weapon script paths — ordered by WeaponID enum
const WEAPON_SCRIPTS: Array[String] = [
	"res://scripts/weapons/EnergyRifle.gd",
	"res://scripts/weapons/ArcBow.gd",
	"res://scripts/weapons/PhotonBlade.gd",
	"res://scripts/weapons/GravityCannon.gd",
	"res://scripts/weapons/WindLauncher.gd",
	"res://scripts/weapons/IceBlaster.gd",
	"res://scripts/weapons/FlameCannon.gd",
	"res://scripts/weapons/VoidSpear.gd",
]

# ── State ──────────────────────────────────────────────────────────────────────

var active_weapon:    WeaponBase = null
var _weapon_id:       int        = 0   # Current WeaponID index
var _owner:           PlayerController = null

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	_owner = _find_owner()

	# Wire HealthSystem → ultimate energy gain
	var hs: HealthSystem = get_parent().get_node_or_null("HealthSystem")
	if hs:
		hs.hp_changed.connect(_on_hp_changed)

	EventBus.player_killed.connect(_on_player_killed)


# ── Public API ─────────────────────────────────────────────────────────────────

## Equip a weapon by WeaponID index.
func equip_weapon(weapon_id: int) -> void:
	# Remove current weapon node
	if active_weapon != null:
		active_weapon.queue_free()
		active_weapon = null

	_weapon_id = weapon_id
	var script_path: String = WEAPON_SCRIPTS[weapon_id]
	var weapon_node := Node2D.new()
	weapon_node.set_script(load(script_path))
	weapon_node.name = "ActiveWeapon"

	# Add MuzzlePoint marker
	var mp := Marker2D.new()
	mp.name     = "MuzzlePoint"
	mp.position = Vector2(28.0, -20.0)   # Forward and slightly up
	weapon_node.add_child(mp)

	# Add required audio & VFX nodes
	_add_audio_nodes(weapon_node)
	_add_vfx_nodes(weapon_node)

	add_child(weapon_node)
	active_weapon = weapon_node as WeaponBase

	weapon_equipped.emit(active_weapon)
	EventBus.weapon_switched.emit(_get_owner_id(), weapon_id)

	if OS.is_debug_build():
		print("[WeaponSlot] Equipped weapon id=%d" % weapon_id)


## Process weapon inputs. Called by PlayerController._physics_process.
func process_weapons(fire_primary: bool, fire_secondary: bool, fire_ultimate: bool) -> void:
	if active_weapon == null:
		return
	if fire_primary:
		active_weapon.try_primary()
	if fire_secondary:
		active_weapon.try_secondary()
	if fire_ultimate:
		active_weapon.try_ultimate()


## Reset weapon state on respawn.
func reset() -> void:
	if active_weapon:
		active_weapon.reset()


## Get current weapon ID.
func get_weapon_id() -> int:
	return _weapon_id


# ── Private ────────────────────────────────────────────────────────────────────

func _on_hp_changed(current: float, maximum: float) -> void:
	## Ultimate gains energy when damage is dealt (listen via HealthSystem changes)
	## We infer damage from the delta — better than tracking separately
	if active_weapon == null:
		return
	var prev_ratio: float = (current + 1.0) / maximum   # Approximate
	active_weapon.add_ultimate_energy(WeaponBase.ULTIMATE_ENERGY_PER_DAMAGE)


func _on_player_killed(_victim_id: int, killer_id: int, _weapon_id: int) -> void:
	if killer_id == _get_owner_id() and active_weapon != null:
		active_weapon.add_ultimate_energy(WeaponBase.ULTIMATE_ENERGY_PER_KILL)


func _get_owner_id() -> int:
	return _owner.peer_id if _owner else -1


func _find_owner() -> PlayerController:
	var p: Node = get_parent()
	if p is PlayerController:
		return p as PlayerController
	return null


func _add_audio_nodes(weapon_node: Node) -> void:
	for slot_name in ["SFXFire", "SFXSecondary", "SFXUltimate"]:
		var audio := AudioStreamPlayer2D.new()
		audio.name = slot_name
		audio.max_distance = 1200.0
		weapon_node.add_child(audio)


func _add_vfx_nodes(weapon_node: Node) -> void:
	var muzzle := GPUParticles2D.new()
	muzzle.name = "MuzzleFlash"
	muzzle.one_shot = true
	muzzle.emitting = false
	muzzle.amount   = 12
	muzzle.lifetime = 0.2
	weapon_node.add_child(muzzle)

	var anim := AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	weapon_node.add_child(anim)
