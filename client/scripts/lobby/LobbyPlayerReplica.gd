## LobbyPlayerReplica — Other Online Players Visible in the Lobby
##
## Receives position updates from LobbyPresenceManager and smoothly
## interpolates to show other players walking around the lobby world.

class_name LobbyPlayerReplica
extends CharacterBody2D

# ── Constants ──────────────────────────────────────────────────────────────────

const INTERP_SPEED: float = 12.0

# ── Node References ────────────────────────────────────────────────────────────

@onready var sprite:      Node2D          = $Visuals
@onready var anim_player: AnimationPlayer = $AnimationPlayer
@onready var name_label:  Label           = $NameLabel
@onready var level_badge: Label           = $LevelBadge
@onready var emote_bubble:Node2D          = $EmoteBubble

# ── State ──────────────────────────────────────────────────────────────────────

var _target_pos:    Vector2 = Vector2.ZERO
var _player_id:     String  = ""
var _facing:        int     = 1

# ── Public API ─────────────────────────────────────────────────────────────────

func setup(info: Dictionary) -> void:
	_player_id        = info.get("id",    "")
	name_label.text   = info.get("name",  "Guardian")
	level_badge.text  = "Lv.%d" % info.get("level", 1)
	_target_pos       = info.get("pos",   Vector2.ZERO)
	global_position   = _target_pos


func move_to(pos: Vector2) -> void:
	_facing    = 1 if pos.x > _target_pos.x else (-1 if pos.x < _target_pos.x else _facing)
	_target_pos = pos


func play_emote(emote_id: String) -> void:
	var anim: String = "emote_" + emote_id
	if anim_player.has_animation(anim):
		anim_player.play(anim)
	emote_bubble.visible = true
	get_tree().create_timer(2.5).timeout.connect(func(): emote_bubble.visible = false)


# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	emote_bubble.visible = false
	if anim_player.has_animation("idle"):
		anim_player.play("idle")


func _process(delta: float) -> void:
	var dist: float = global_position.distance_to(_target_pos)
	global_position = global_position.lerp(_target_pos, INTERP_SPEED * delta)
	sprite.scale.x  = float(_facing)

	if dist > 15.0:
		if anim_player.current_animation != "run":
			if anim_player.has_animation("run"):
				anim_player.play("run")
	else:
		if anim_player.current_animation != "idle":
			if anim_player.has_animation("idle"):
				anim_player.play("idle")
