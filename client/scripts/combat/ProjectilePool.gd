## ProjectilePool — Object Pool for Projectiles
##
## Autoload singleton. Manages a shared pool of Projectile instances
## to avoid runtime instantiation and GC pressure during combat.
##
## Usage:
##   var p := ProjectilePool.get_projectile()
##   p.activate(config, spawn_position)
##
## Projectile calls ProjectilePool.return_projectile(self) when done.
##
## Add to autoloads in project.godot:
##   ProjectilePool="*res://scripts/combat/ProjectilePool.gd"

extends Node

# ── Constants ──────────────────────────────────────────────────────────────────

const PROJECTILE_SCENE := preload("res://scenes/combat/Projectile.tscn")

## Total pool size — enough for 8 players firing at high rate
const POOL_SIZE: int = 128

# ── State ──────────────────────────────────────────────────────────────────────

var _pool:       Array[Projectile] = []
var _active_set: Array[Projectile] = []

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	_prewarm()


# ── Public API ─────────────────────────────────────────────────────────────────

## Get a projectile from the pool. Returns null if pool exhausted (unlikely).
func get_projectile() -> Projectile:
	if _pool.is_empty():
		# Grow pool dynamically in worst case
		push_warning("[ProjectilePool] Pool exhausted — growing by 16.")
		_grow(16)

	var p: Projectile = _pool.pop_back()
	_active_set.append(p)
	return p


## Return a projectile to the pool. Called by Projectile.release().
func return_projectile(p: Projectile) -> void:
	var idx: int = _active_set.find(p)
	if idx >= 0:
		_active_set.remove_at(idx)
	if not _pool.has(p):
		_pool.append(p)


## Convenience: get + activate in one call.
func fire(config: Dictionary, spawn_pos: Vector2) -> Projectile:
	var p: Projectile = get_projectile()
	if p:
		p.activate(config, spawn_pos)
	return p


# ── Private ────────────────────────────────────────────────────────────────────

func _prewarm() -> void:
	_grow(POOL_SIZE)
	if OS.is_debug_build():
		print("[ProjectilePool] Pre-warmed %d projectiles." % POOL_SIZE)


func _grow(count: int) -> void:
	for i in range(count):
		var p: Projectile = PROJECTILE_SCENE.instantiate()
		add_child(p)
		_pool.append(p)
