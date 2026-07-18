## LobbyPortal — Entry Point to Menus/Modes
##
## A glowing animated portal ring on the sky island.
## Player walks into it (or presses E) to activate the linked screen.

class_name LobbyPortal
extends Area2D

# ── Signals ────────────────────────────────────────────────────────────────────

signal activated(screen_id: String)

# ── State ──────────────────────────────────────────────────────────────────────

var _screen_id:    String
var _label_text:   String
var _portal_color: Color
var _player_inside:bool = false

# ── Node References ────────────────────────────────────────────────────────────

@onready var glow_ring:    Node2D          = $GlowRing
@onready var portal_label: Label           = $PortalLabel
@onready var particles:    GPUParticles2D  = $PortalParticles
@onready var hint:         Label           = $HintLabel
@onready var anim_player:  AnimationPlayer = $AnimationPlayer

# ── Public API ─────────────────────────────────────────────────────────────────

func setup(screen_id: String, label_text: String, portal_color: Color) -> void:
	_screen_id    = screen_id
	_label_text   = label_text
	_portal_color = portal_color


func interact(_caller: Node = null) -> void:
	activated.emit(_screen_id)
	AudioManager.play_ui_sfx("sfx_portal_enter")
	_pulse_animation()


# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	portal_label.text = _label_text
	particles.modulate = _portal_color
	hint.text = "[E] Enter"
	hint.visible = false

	if anim_player.has_animation("portal_spin"):
		anim_player.play("portal_spin")

	# Tween glow pulsing
	var tween := create_tween().set_loops()
	tween.tween_property(glow_ring, "modulate:a", 0.5, 1.2)
	tween.tween_property(glow_ring, "modulate:a", 1.0, 1.2)


func _process(_delta: float) -> void:
	if _player_inside and Input.is_action_just_pressed("interact"):
		interact()


# ── Private ────────────────────────────────────────────────────────────────────

func _on_body_entered(body: Node) -> void:
	if body is LobbyPlayer:
		_player_inside = true
		hint.visible   = true
		var tween := create_tween()
		tween.tween_property(hint, "modulate:a", 1.0, 0.2)


func _on_body_exited(body: Node) -> void:
	if body is LobbyPlayer:
		_player_inside = false
		var tween := create_tween()
		tween.tween_property(hint, "modulate:a", 0.0, 0.2)
		tween.tween_callback(func(): hint.visible = false)


func _pulse_animation() -> void:
	var tween := create_tween()
	tween.tween_property(particles, "scale", Vector2(1.5, 1.5), 0.15)
	tween.tween_property(particles, "scale", Vector2(1.0, 1.0), 0.15)
