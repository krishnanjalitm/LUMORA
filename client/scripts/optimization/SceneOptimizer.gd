## SceneOptimizer — Level of Detail & Visibility Culling
##
## Attached to LobbyWorld and game levels to improve rendering performance:
##   - Disable particles when off-screen
##   - LOD: reduce physics/animation updates for distant objects
##   - Limit concurrent GPUParticles2D systems

class_name SceneOptimizer
extends Node

# ── Constants ──────────────────────────────────────────────────────────────────

const CULL_DISTANCE:        float = 1200.0   ## Hide particles beyond this px
const PHYSICS_LOD_DISTANCE: float = 600.0    ## Reduce physics updates here
const MAX_ACTIVE_PARTICLES: int   = 24        ## Cap simultaneous particle systems
const OPTIMIZE_INTERVAL:    float = 0.5       ## How often to run culling (seconds)

# ── State ──────────────────────────────────────────────────────────────────────

var _particles:      Array[GPUParticles2D] = []
var _camera_pos:     Vector2               = Vector2.ZERO
var _optimize_timer: float                 = 0.0

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	if SettingsManager.quality_preset == SettingsManager.QualityPreset.LOW:
		MAX_ACTIVE_PARTICLES = 8
	_discover_particles()


func _process(delta: float) -> void:
	_optimize_timer += delta
	if _optimize_timer >= OPTIMIZE_INTERVAL:
		_optimize_timer = 0.0
		_run_optimization()


# ── Public API ─────────────────────────────────────────────────────────────────

## Call when the scene loads to gather all particle systems.
func refresh_particle_list() -> void:
	_particles.clear()
	_discover_particles()


# ── Private ────────────────────────────────────────────────────────────────────

func _discover_particles() -> void:
	var root: Node = get_tree().current_scene
	if root == null:
		return
	_collect_particles(root)


func _collect_particles(node: Node) -> void:
	if node is GPUParticles2D:
		_particles.append(node as GPUParticles2D)
	for child in node.get_children():
		_collect_particles(child)


func _run_optimization() -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam:
		_camera_pos = cam.global_position

	if not SettingsManager.particles_enabled:
		for p in _particles:
			if is_instance_valid(p):
				p.emitting = false
		return

	var active_count: int = 0
	for p in _particles:
		if not is_instance_valid(p):
			continue
		var dist: float = _camera_pos.distance_to(p.global_position)
		if dist > CULL_DISTANCE:
			p.emitting = false
		elif active_count < MAX_ACTIVE_PARTICLES:
			p.emitting = true
			active_count += 1
		else:
			p.emitting = false
