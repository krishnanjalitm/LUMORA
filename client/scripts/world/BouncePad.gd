## BouncePad — Spring Launcher
##
## Area2D that launches any PlayerController entering it.
## Supports directional bounce (set bounce_direction in editor) and
## variable impulse strength.
##
## Usage:
##   1. Place BouncePad.tscn in your level.
##   2. Rotate the node so bounce_direction points the desired way.
##   3. Adjust impulse_strength in the Inspector.

class_name BouncePad
extends Area2D

# ── Exports ────────────────────────────────────────────────────────────────────

## Direction of launch (normalized automatically at runtime).
@export var bounce_direction: Vector2 = Vector2(0.0, -1.0)

## Launch speed in px/s.
@export var impulse_strength: float = 1100.0

## Cooldown so a player can't trigger it multiple times mid-air.
@export var cooldown: float = 0.4

## Visual pulse on trigger.
@export var animate_on_trigger: bool = true

# ── Node References ────────────────────────────────────────────────────────────

@onready var anim_player:  AnimationPlayer = $AnimationPlayer
@onready var particles:    GPUParticles2D  = $BounceParticles
@onready var sprite:       Sprite2D        = $Sprite2D

# ── State ──────────────────────────────────────────────────────────────────────

var _cooldown_timer: float = 0.0

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	bounce_direction = bounce_direction.normalized()


func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta


# ── Handlers ──────────────────────────────────────────────────────────────────

func _on_body_entered(body: Node) -> void:
	if _cooldown_timer > 0.0:
		return

	# Accept CharacterBody2D with a PlayerController script
	var controller: PlayerController = _get_controller(body)
	if controller == null:
		return

	var impulse: Vector2 = bounce_direction * impulse_strength
	controller.apply_bounce(impulse)

	_cooldown_timer = cooldown
	_trigger_visual()


# ── Private ────────────────────────────────────────────────────────────────────

func _get_controller(body: Node) -> PlayerController:
	if body is PlayerController:
		return body as PlayerController
	# If body is a child, look one level up
	if body.get_parent() is PlayerController:
		return body.get_parent() as PlayerController
	return null


func _trigger_visual() -> void:
	particles.restart()
	if animate_on_trigger and anim_player.has_animation("bounce"):
		anim_player.play("bounce")
