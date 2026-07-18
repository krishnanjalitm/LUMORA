## MovementHUD — In-game HUD for Phase 2 testing
##
## Displays:
##   - Health bar
##   - Jetpack fuel gauge
##   - Dash cooldown indicator
##   - Grapple hook status
##   - Jump state (grounded / airborne / wall-slide)
##   - FPS counter (debug)
##
## Wired to PlayerController via signal connections set in _ready.

class_name MovementHUD
extends CanvasLayer

# ── Node References ────────────────────────────────────────────────────────────

@onready var health_bar:     ProgressBar = $Root/HealthRow/HealthBar
@onready var fuel_bar:       ProgressBar = $Root/FuelRow/FuelBar
@onready var dash_bar:       ProgressBar = $Root/DashRow/DashBar
@onready var status_label:   Label       = $Root/StatusLabel
@onready var fps_label:      Label       = $Root/FPSLabel
@onready var grapple_icon:   TextureRect = $Root/GrappleIcon

# ── State ──────────────────────────────────────────────────────────────────────

var _player: PlayerController = null
var _dash_cooldown_max: float = 0.9
var _dash_timer_local:  float = 0.0

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	health_bar.value = 100.0
	fuel_bar.value   = 100.0
	dash_bar.value   = 100.0
	fps_label.visible = OS.is_debug_build()


func _process(delta: float) -> void:
	# FPS
	if fps_label.visible:
		fps_label.text = "FPS: %d" % Engine.get_frames_per_second()

	# Dash bar refills over time (mirrors PlayerController._dash_cooldown)
	if _dash_timer_local < _dash_cooldown_max:
		_dash_timer_local += delta
		dash_bar.value = (_dash_timer_local / _dash_cooldown_max) * 100.0

	# Live player state polling (avoids signal spam for continuous states)
	if _player == null:
		return

	_update_status_label()


# ── Public API ─────────────────────────────────────────────────────────────────

## Call after the Player node enters the scene tree.
func bind_player(player: PlayerController) -> void:
	_player = player

	# Connect jetpack fuel signal
	var jetpack: JetpackSystem = player.get_node_or_null("JetpackSystem")
	if jetpack:
		jetpack.fuel_changed.connect(_on_fuel_changed)

	# Connect grapple signals
	var grapple: GrappleHook = player.get_node_or_null("GrappleHook")
	if grapple:
		grapple.hook_attached.connect(_on_grapple_attached)
		grapple.hook_released.connect(_on_grapple_released)

	# Connect EventBus for dash / ability events
	EventBus.ability_activated.connect(_on_ability_activated)


func set_health(current: float, maximum: float) -> void:
	health_bar.value = (current / maximum) * 100.0


# ── Signal Handlers ────────────────────────────────────────────────────────────

func _on_fuel_changed(ratio: float) -> void:
	fuel_bar.value = ratio * 100.0


func _on_grapple_attached(_anchor: Vector2) -> void:
	grapple_icon.modulate = Color(0.3, 1.0, 0.5)


func _on_grapple_released() -> void:
	grapple_icon.modulate = Color(1.0, 1.0, 1.0)


func _on_ability_activated(player_id: int, ability_id: String) -> void:
	match ability_id:
		"ground_dash", "air_dash":
			_dash_timer_local = 0.0
			dash_bar.value    = 0.0


# ── Private ────────────────────────────────────────────────────────────────────

func _update_status_label() -> void:
	if _player == null:
		return
	var snap: Dictionary = _player.get_state_snapshot()
	var parts: Array[String] = []
	if snap.get("grounded", false):
		parts.append("GROUNDED")
	if snap.get("wall_slide", false):
		parts.append("WALL SLIDE")
	if snap.get("dashing", false):
		parts.append("DASHING")
	status_label.text = " | ".join(parts)
