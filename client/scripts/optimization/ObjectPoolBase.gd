## ObjectPoolBase — Generic Object Pool for Performance Optimization
##
## Base class for any node pool. Subclass and override _create_instance().
## Eliminates allocation overhead for frequently spawned objects
## (projectiles, particles, damage numbers, hit effects, etc.)

class_name ObjectPoolBase
extends Node

# ── State ──────────────────────────────────────────────────────────────────────

var _pool:       Array[Node] = []
var _active:     Array[Node] = []
var _pool_size:  int         = 0
var _max_size:   int         = 64
var _expand_count: int       = 8   ## How many objects to create when pool is empty

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	set_process(false)   ## Pools don't need per-frame updates


# ── Configuration ──────────────────────────────────────────────────────────────

func configure(initial_size: int, max_size: int = 64) -> void:
	_max_size = max_size
	_prewarm(initial_size)


# ── Public API ─────────────────────────────────────────────────────────────────

## Get an object from the pool. Creates a new one if pool is empty (up to max_size).
func acquire() -> Node:
	var obj: Node = null

	if not _pool.is_empty():
		obj = _pool.pop_back()
	elif _active.size() + _pool.size() < _max_size:
		obj = _create_instance()
		add_child(obj)
		_pool_size += 1
	else:
		## Pool exhausted — reuse oldest active object
		if not _active.is_empty():
			obj = _active.pop_front()
			_reset_instance(obj)

	if obj == null:
		obj = _create_instance()
		add_child(obj)
		_pool_size += 1

	_active.append(obj)
	obj.visible = true
	return obj


## Return an object to the pool for reuse.
func release(obj: Node) -> void:
	if obj == null:
		return
	var idx: int = _active.find(obj)
	if idx >= 0:
		_active.remove_at(idx)
	_reset_instance(obj)
	obj.visible = false
	_pool.append(obj)


## Return all active objects to pool.
func release_all() -> void:
	for obj in _active.duplicate():
		release(obj)


## Current pool statistics.
func get_stats() -> Dictionary:
	return {
		"pool_size":   _pool.size(),
		"active":      _active.size(),
		"total":       _pool_size,
		"max":         _max_size,
	}


# ── Protected (Override in subclasses) ────────────────────────────────────────

## Create a new instance for the pool.
## Must be overridden in subclass.
func _create_instance() -> Node:
	push_error("[ObjectPoolBase] _create_instance() not overridden!")
	return Node.new()


## Reset an object before returning to pool.
func _reset_instance(obj: Node) -> void:
	if obj.has_method("reset"):
		obj.reset()


# ── Private ────────────────────────────────────────────────────────────────────

func _prewarm(count: int) -> void:
	for _i in range(count):
		var obj := _create_instance()
		add_child(obj)
		obj.visible = false
		_pool.append(obj)
		_pool_size += 1
