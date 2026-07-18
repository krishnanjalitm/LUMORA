## LobbyPlayer — The Player Avatar in the Lobby World
##
## A simplified character controller for the lobby:
##   - Walk, Run, Jump (Phase 2 movement)
##   - Emote system (10 emotes)
##   - Interact with NPCs and portals (E key / circle button)
##   - Idle animation with breathing
##
## This is NOT a CharacterBody2D combat controller.
## It uses the same animations but no weapons, health, or networking.

class_name LobbyPlayer
extends CharacterBody2D

# ── Constants ──────────────────────────────────────────────────────────────────

const C := preload("res://scripts/utilities/LumoraConstants.gd")

const WALK_SPEED:    float = 210.0
const RUN_SPEED:     float = 360.0
const JUMP_VEL:      float = -520.0
const GROUND_DECEL:  float = 1400.0
const INTERACT_DIST: float = 90.0

## Emote hotkeys [1–9, 0]
const EMOTE_KEYS: Array[Key] = [
	KEY_1, KEY_2, KEY_3, KEY_4, KEY_5,
	KEY_6, KEY_7, KEY_8, KEY_9, KEY_0
]
const EMOTE_IDS: Array[String] = [
	"wave","dance","heart","gg","thumbs_up",
	"laugh","angry","sleep","celebrate","emote_custom"
]

# ── Signals ────────────────────────────────────────────────────────────────────

signal emote_played(emote_id: String)
signal interact_triggered(target: Node)

# ── Node References ────────────────────────────────────────────────────────────

@onready var sprite:       Node2D           = $Visuals
@onready var anim_player:  AnimationPlayer  = $AnimationPlayer
@onready var interact_area:Area2D           = $InteractArea
@onready var emote_bubble: Node2D           = $EmoteBubble
@onready var name_label:   Label            = $NameLabel

# ── State ──────────────────────────────────────────────────────────────────────

var _facing:        int   = 1
var _is_grounded:   bool  = false
var _is_running:    bool  = false
var _is_emoting:    bool  = false
var _emote_timer:   float = 0.0

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	name_label.text = PlayerData.display_name
	_play_anim("idle")


func _physics_process(delta: float) -> void:
	_process_gravity(delta)
	_process_movement(delta)
	_process_jump()
	_process_interact()
	_process_emotes()
	_process_emote_timer(delta)

	move_and_slide()
	_update_animation()
	sprite.scale.x = float(_facing)


# ── Input ──────────────────────────────────────────────────────────────────────

func _process_gravity(delta: float) -> void:
	_is_grounded = is_on_floor()
	if not _is_grounded:
		velocity.y += C.GRAVITY * delta
		velocity.y  = minf(velocity.y, C.MAX_FALL_SPEED)
	elif velocity.y > 0:
		velocity.y = 0.0


func _process_movement(delta: float) -> void:
	if _is_emoting:
		velocity.x = move_toward(velocity.x, 0.0, GROUND_DECEL * delta)
		return

	var h: int = (1 if Input.is_action_pressed("move_right") else 0) - \
	             (1 if Input.is_action_pressed("move_left")  else 0)

	_is_running = Input.is_action_pressed("sprint") and _is_grounded and h != 0
	var target_spd: float = RUN_SPEED if _is_running else WALK_SPEED

	if h != 0:
		_facing = h
		velocity.x = move_toward(velocity.x, float(h) * target_spd, 1200.0 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, GROUND_DECEL * delta)


func _process_jump() -> void:
	if _is_grounded and Input.is_action_just_pressed("jump") and not _is_emoting:
		velocity.y = JUMP_VEL


func _process_interact() -> void:
	if not Input.is_action_just_pressed("interact"):
		return
	for body in interact_area.get_overlapping_bodies():
		if body.has_method("interact"):
			body.interact(self)
			interact_triggered.emit(body)
			return
	for area in interact_area.get_overlapping_areas():
		if area.has_method("interact"):
			area.interact(self)
			interact_triggered.emit(area)
			return


func _process_emotes() -> void:
	if _is_emoting:
		return
	for i in range(EMOTE_KEYS.size()):
		if Input.is_key_pressed(EMOTE_KEYS[i]):
			_play_emote(EMOTE_IDS[i])
			return

	# Z key = emote wheel (Phase 7 adds the wheel UI)
	if Input.is_action_just_pressed("emote"):
		_play_emote("wave")


func _process_emote_timer(delta: float) -> void:
	if _is_emoting:
		_emote_timer -= delta
		if _emote_timer <= 0.0:
			_is_emoting = false
			_play_anim("idle")


# ── Animation ──────────────────────────────────────────────────────────────────

func _update_animation() -> void:
	if _is_emoting:
		return
	if not _is_grounded:
		_play_anim("fall" if velocity.y > 0 else "jump")
	elif abs(velocity.x) > 20.0:
		_play_anim("sprint" if _is_running else "run")
	else:
		_play_anim("idle")


func _play_anim(anim: String) -> void:
	if anim_player.has_animation(anim) and anim_player.current_animation != anim:
		anim_player.play(anim)


# ── Emotes ─────────────────────────────────────────────────────────────────────

func _play_emote(emote_id: String) -> void:
	_is_emoting    = true
	_emote_timer   = 2.5
	var anim: String = "emote_" + emote_id
	if anim_player.has_animation(anim):
		anim_player.play(anim)
		_emote_timer = anim_player.get_animation(anim).length if anim_player.get_animation(anim) else 2.5
	else:
		_play_anim("idle")
	emote_bubble.visible = true
	LobbyPresenceManager.broadcast_emote(emote_id)
	emote_played.emit(emote_id)
	await get_tree().create_timer(_emote_timer).timeout
	emote_bubble.visible = false


# ── Public API ─────────────────────────────────────────────────────────────────

func play_emote(emote_id: String) -> void:
	_play_emote(emote_id)
