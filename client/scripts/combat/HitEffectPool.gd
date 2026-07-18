## HitEffect — Reusable impact VFX spawner
##
## Autoload that listens to EventBus.weapon_hit and spawns
## a pre-pooled HitEffect particle burst at the impact point.
## Each weapon element has its own color profile.
##
## Add to project.godot autoloads:
##   HitEffectPool="*res://scripts/combat/HitEffectPool.gd"

extends Node

# ── Constants ──────────────────────────────────────────────────────────────────

const HIT_EFFECT_SCENE := preload("res://scenes/combat/HitEffect.tscn")
const POOL_SIZE: int = 32

# ── Element → Color mapping (mirrors LumoraConstants.ELEMENT_COLORS) ──────────

const ELEMENT_COLORS: Dictionary = {
	0: Color(1.0, 1.0, 1.0),     # NONE  — white
	1: Color(1.0, 0.35, 0.1),    # FIRE
	2: Color(0.15, 0.6,  1.0),   # WATER
	3: Color(0.7,  1.0,  0.7),   # WIND
	4: Color(1.0,  0.95, 0.1),   # LIGHTNING
	5: Color(0.6,  0.95, 1.0),   # ICE
	6: Color(0.3,  0.85, 0.3),   # NATURE
	7: Color(0.5,  0.2,  0.7),   # SHADOW
	8: Color(1.0,  0.98, 0.88),  # LIGHT
}

# ── State ──────────────────────────────────────────────────────────────────────

var _pool: Array[Node2D] = []

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	_prewarm()
	EventBus.weapon_hit.connect(_on_weapon_hit)


# ── Public API ─────────────────────────────────────────────────────────────────

func spawn(world_pos: Vector2, element: int = 0) -> void:
	if _pool.is_empty():
		_grow(8)
	var effect: Node2D = _pool.pop_back()
	effect.global_position = world_pos
	effect.visible         = true
	var col: Color = ELEMENT_COLORS.get(element, Color.WHITE)
	_activate_effect(effect, col)


func return_effect(effect: Node2D) -> void:
	effect.visible = false
	_pool.append(effect)


# ── Private ────────────────────────────────────────────────────────────────────

func _prewarm() -> void:
	_grow(POOL_SIZE)


func _grow(count: int) -> void:
	for i in range(count):
		var effect: Node2D = HIT_EFFECT_SCENE.instantiate()
		get_tree().current_scene.add_child(effect) if get_tree().current_scene else add_child(effect)
		effect.visible = false
		_pool.append(effect)


func _activate_effect(effect: Node2D, col: Color) -> void:
	for child in effect.get_children():
		if child is GPUParticles2D:
			child.modulate = col
			child.restart()
	## Auto-return after longest particle lifetime
	get_tree().create_timer(1.2).timeout.connect(func(): return_effect(effect))


func _on_weapon_hit(_shooter_id: int, _target_id: int, _weapon_id: int,
		_damage: float, position: Vector2) -> void:
	spawn(position, 0)   # Generic — weapon-specific element passed in Phase 7 skin system
