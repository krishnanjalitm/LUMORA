## DamageNumberPool — Autoload managing the damage number pool
##
## Maintains a pool of DamageNumber nodes as children of a CanvasLayer.
## Listens to EventBus.damage_dealt and spawns numbers automatically.
##
## Add to project.godot autoloads:
##   DamageNumberPool="*res://scripts/ui/DamageNumberPool.gd"

extends CanvasLayer

# ── Constants ──────────────────────────────────────────────────────────────────

const DAMAGE_NUMBER_SCENE := preload("res://scenes/ui/DamageNumber.tscn")
const POOL_SIZE:  int = 40

# ── State ──────────────────────────────────────────────────────────────────────

var _pool:   Array[DamageNumber] = []

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	layer = 10   # Render above game world
	_prewarm()
	EventBus.damage_dealt.connect(_on_damage_dealt)


# ── Public API ─────────────────────────────────────────────────────────────────

func spawn(damage: float, is_crit: bool, world_pos: Vector2) -> void:
	if _pool.is_empty():
		_grow(8)
	var dn: DamageNumber = _pool.pop_back()
	if dn:
		dn.activate(damage, is_crit, world_pos)


func return_number(dn: DamageNumber) -> void:
	_pool.append(dn)


# ── Private ────────────────────────────────────────────────────────────────────

func _prewarm() -> void:
	_grow(POOL_SIZE)


func _grow(count: int) -> void:
	for i in range(count):
		var dn: DamageNumber = DAMAGE_NUMBER_SCENE.instantiate()
		add_child(dn)
		_pool.append(dn)


func _on_damage_dealt(_target_id: int, damage: float, is_crit: bool, position: Vector2) -> void:
	spawn(damage, is_crit, position)
