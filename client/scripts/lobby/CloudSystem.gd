## CloudSystem — Animated Parallax Cloud Layers
##
## Spawns and animates multiple layers of clouds across the lobby sky.
## Layer 0: distant small (slow) — parallax 0.2
## Layer 1: mid clouds          — parallax 0.5
## Layer 2: near large clouds   — parallax 0.85
## Each layer has its own color, speed, scale, and opacity range.
##
## Also spawns cherry blossom petal particles that fall gently.

class_name CloudSystem
extends Node2D

# ── Constants ──────────────────────────────────────────────────────────────────

const SCREEN_W:   float = 2400.0
const SCREEN_H:   float = 800.0
const PETAL_POOL: int   = 60

class CloudLayer:
	var color:       Color
	var speed:       float
	var scale_range: Vector2
	var alpha_range: Vector2
	var y_range:     Vector2
	var count:       int

	func _init(c, s, sc, al, yr, n):
		color = c; speed = s; scale_range = sc; alpha_range = al; y_range = yr; count = n

const LAYERS: Array = [
	# color                          speed  scale_range           alpha_range        y_range           count
	[Color(0.85, 0.85, 0.95, 1.0),  12.0,  Vector2(0.4,  0.8),  Vector2(0.3, 0.5), Vector2(-400,-250), 8 ],
	[Color(0.92, 0.90, 0.98, 1.0),  22.0,  Vector2(0.7,  1.2),  Vector2(0.4, 0.65),Vector2(-300,-150), 6 ],
	[Color(1.0,  0.98, 1.0,  1.0),  35.0,  Vector2(1.0,  1.8),  Vector2(0.55,0.80),Vector2(-200,-80),  5 ],
]

# ── Node References ────────────────────────────────────────────────────────────

@onready var petal_particles: GPUParticles2D = $PetalParticles

# ── State ──────────────────────────────────────────────────────────────────────

var _cloud_nodes: Array[ColorRect] = []
var _cloud_data:  Array[Dictionary] = []   ## per-cloud: { speed, layer }

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	_spawn_all_clouds()
	_setup_petals()


func _process(delta: float) -> void:
	_animate_clouds(delta)


# ── Cloud Spawning ─────────────────────────────────────────────────────────────

func _spawn_all_clouds() -> void:
	for layer_idx in range(LAYERS.size()):
		var L: Array = LAYERS[layer_idx]
		var count:   int    = L[6]
		for i in range(count):
			_spawn_cloud(layer_idx, randf_range(-SCREEN_W * 0.5, SCREEN_W * 0.5))


func _spawn_cloud(layer_idx: int, start_x: float) -> void:
	var L:     Array = LAYERS[layer_idx]
	var color: Color = L[0]
	var sc:    float = randf_range(L[2].x, L[2].y)
	var al:    float = randf_range(L[3].x, L[3].y)
	var y:     float = randf_range(L[4].x, L[4].y)
	var speed: float = L[1] * randf_range(0.7, 1.3)

	var cloud := _create_cloud_rect(color, al, sc)
	cloud.position = Vector2(start_x, y)
	cloud.z_index  = -10 + layer_idx
	add_child(cloud)

	_cloud_nodes.append(cloud)
	_cloud_data.append({
		"speed": speed,
		"layer": layer_idx,
		"scale": sc,
		"y":     y,
	})


func _create_cloud_rect(base_color: Color, alpha: float, scale: float) -> ColorRect:
	var w: float = randf_range(180, 320) * scale
	var h: float = randf_range(40, 80)  * scale

	var rect := ColorRect.new()
	rect.size  = Vector2(w, h)
	rect.pivot_offset = rect.size * 0.5
	rect.color = Color(base_color.r, base_color.g, base_color.b, alpha)

	# Rounded cloud illusion: stack multiple ellipses (simplified with children)
	var bump_count: int = randi_range(2, 4)
	for i in range(bump_count):
		var bump := ColorRect.new()
		var bw:  float = randf_range(w * 0.3, w * 0.6)
		var bh:  float = randf_range(h * 0.8, h * 1.3)
		bump.size  = Vector2(bw, bh)
		bump.color = rect.color
		bump.position = Vector2(randf_range(0, w - bw), -bh * 0.3)
		rect.add_child(bump)

	return rect


# ── Animation ──────────────────────────────────────────────────────────────────

func _animate_clouds(delta: float) -> void:
	for i in range(_cloud_nodes.size()):
		var cloud: ColorRect = _cloud_nodes[i]
		var data:  Dictionary = _cloud_data[i]
		cloud.position.x += data.speed * delta

		# Wrap around
		if cloud.position.x > SCREEN_W * 0.6:
			cloud.position.x = -SCREEN_W * 0.6
			cloud.position.y  = randf_range(
				float(LAYERS[data.layer][4].x),
				float(LAYERS[data.layer][4].y)
			)


# ── Petal Particles ────────────────────────────────────────────────────────────

func _setup_petals() -> void:
	petal_particles.emitting     = true
	petal_particles.amount       = PETAL_POOL
	petal_particles.lifetime     = 8.0
	petal_particles.randomness   = 0.8
	petal_particles.local_coords = false


## Tint clouds to match day/night ambient color.
func apply_sky_tint(sky_color: Color) -> void:
	for cloud in _cloud_nodes:
		var base: Color = cloud.color
		cloud.color = base.blend(Color(sky_color.r, sky_color.g, sky_color.b, 0.0))
