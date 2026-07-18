## LobbyNPC — Non-Player Character in the Lobby
##
## Stands at a fixed position, plays an idle/breathing animation,
## shows a hint label above them, and emits interacted when a player presses E.
## Role-based dialogue and screen routing is handled by LobbyWorld.

class_name LobbyNPC
extends CharacterBody2D

# ── Signals ────────────────────────────────────────────────────────────────────

signal interacted(npc: LobbyNPC)

# ── Node References ────────────────────────────────────────────────────────────

@onready var sprite:        Sprite2D        = $Sprite2D
@onready var anim_player:   AnimationPlayer = $AnimationPlayer
@onready var name_label:    Label           = $NameLabel
@onready var hint_label:    Label           = $HintLabel
@onready var interact_area: Area2D          = $InteractArea
@onready var aura:          GPUParticles2D  = $AuraParticles

# ── State ──────────────────────────────────────────────────────────────────────

var _role:         String = "generic"
var _npc_name:     String = "Villager"
var _hint:         String = ""
var _player_near:  bool   = false

## How often the NPC subtly shifts or waves
const IDLE_WAVE_INTERVAL: float = 6.0
var _idle_timer: float = 0.0

# ── Public API ─────────────────────────────────────────────────────────────────

func setup(role: String, npc_name: String, hint: String) -> void:
	_role     = role
	_npc_name = npc_name
	_hint     = hint
	name_label.text = npc_name
	hint_label.text = "[E] " + hint
	hint_label.visible = false
	_tint_by_role(role)


## Called by LobbyPlayer when E is pressed and this NPC is in range.
func interact(_caller: Node) -> void:
	interacted.emit(self)
	if anim_player.has_animation("emote_wave"):
		anim_player.play("emote_wave")
	AudioManager.play_ui_sfx("sfx_npc_interact")


# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	interact_area.body_entered.connect(_on_body_entered)
	interact_area.body_exited.connect(_on_body_exited)
	if anim_player.has_animation("idle"):
		anim_player.play("idle")


func _process(delta: float) -> void:
	_idle_timer += delta
	if _idle_timer >= IDLE_WAVE_INTERVAL:
		_idle_timer = 0.0
		if anim_player.has_animation("emote_wave"):
			anim_player.play("emote_wave")


# ── Private ────────────────────────────────────────────────────────────────────

func _on_body_entered(body: Node) -> void:
	if body is LobbyPlayer:
		_player_near = true
		hint_label.visible = true
		_show_hint_tween(true)


func _on_body_exited(body: Node) -> void:
	if body is LobbyPlayer:
		_player_near = false
		_show_hint_tween(false)


func _show_hint_tween(show: bool) -> void:
	var tween := create_tween()
	if show:
		hint_label.visible = true
		tween.tween_property(hint_label, "modulate:a", 1.0, 0.25)
	else:
		tween.tween_property(hint_label, "modulate:a", 0.0, 0.25)
		tween.tween_callback(func(): hint_label.visible = false)


func _tint_by_role(role: String) -> void:
	match role:
		"shop_keeper":  aura.modulate = Color(1.0, 0.85, 0.2)
		"quest_giver":  aura.modulate = Color(0.5, 1.0, 0.5)
		"trainer":      aura.modulate = Color(1.0, 0.4, 0.4)
		"archivist":    aura.modulate = Color(0.5, 0.7, 1.0)
		_:              aura.modulate = Color(0.8, 0.8, 1.0)
