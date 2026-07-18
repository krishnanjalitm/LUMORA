## PlayerAnimator — Animation State Machine
##
## Manages all character animations through a clean state machine.
## Wraps AnimationPlayer so PlayerController never touches animation
## names directly — all transitions are here.
##
## Animation States:
##   idle / run / sprint / jump / double_jump / wall_jump /
##   fall / wall_slide / land / land_hard / dash / jetpack / emote
##
## Usage:
##   Call play_* methods from PlayerController.
##   Attach to the same node as PlayerController (child node: PlayerAnimator).

class_name PlayerAnimator
extends Node

# ── Constants ──────────────────────────────────────────────────────────────────

const BLEND_TIME_FAST:   float = 0.05
const BLEND_TIME_NORMAL: float = 0.12
const BLEND_TIME_SLOW:   float = 0.25

## Animation track names — change here if assets use different names
const ANIM_IDLE:        String = "idle"
const ANIM_RUN:         String = "run"
const ANIM_SPRINT:      String = "sprint"
const ANIM_JUMP:        String = "jump"
const ANIM_DOUBLE_JUMP: String = "double_jump"
const ANIM_WALL_JUMP:   String = "wall_jump"
const ANIM_FALL:        String = "fall"
const ANIM_WALL_SLIDE:  String = "wall_slide"
const ANIM_LAND:        String = "land"
const ANIM_LAND_HARD:   String = "land_hard"
const ANIM_DASH:        String = "dash"
const ANIM_JETPACK:     String = "jetpack"
const ANIM_EMOTE:       String = "emote_wave"

# ── Node References ────────────────────────────────────────────────────────────

@onready var anim_player: AnimationPlayer = $AnimationPlayer

# ── State ──────────────────────────────────────────────────────────────────────

var _current_state: String = ""
var _locked:        bool   = false   # Lock prevents interruption during non-looping anims
var _lock_timer:    float  = 0.0

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	anim_player.animation_finished.connect(_on_animation_finished)
	play_idle()


func _process(delta: float) -> void:
	if _locked and _lock_timer > 0.0:
		_lock_timer -= delta
		if _lock_timer <= 0.0:
			_locked = false


# ── Public Animation Methods ──────────────────────────────────────────────────

func play_idle() -> void:
	_play(ANIM_IDLE, BLEND_TIME_NORMAL, true)


func play_run() -> void:
	_play(ANIM_RUN, BLEND_TIME_FAST, true)


func play_sprint() -> void:
	_play(ANIM_SPRINT, BLEND_TIME_FAST, true)


func play_jump() -> void:
	_play(ANIM_JUMP, BLEND_TIME_FAST, false)
	_lock(0.15)


func play_double_jump() -> void:
	_play(ANIM_DOUBLE_JUMP, BLEND_TIME_FAST, false)
	_lock(0.2)


func play_wall_jump() -> void:
	_play(ANIM_WALL_JUMP, BLEND_TIME_FAST, false)
	_lock(0.18)


func play_in_air_rise() -> void:
	_play(ANIM_JUMP, BLEND_TIME_NORMAL, true)


func play_in_air_fall() -> void:
	_play(ANIM_FALL, BLEND_TIME_NORMAL, true)


func play_wall_slide() -> void:
	_play(ANIM_WALL_SLIDE, BLEND_TIME_FAST, true)


func play_land(hard: bool = false) -> void:
	var anim: String = ANIM_LAND_HARD if hard else ANIM_LAND
	_play(anim, BLEND_TIME_FAST, false, true)   # Force-override, non-looping
	_lock(0.25 if hard else 0.12)


func play_dash() -> void:
	_play(ANIM_DASH, BLEND_TIME_FAST, false, true)
	_lock(0.18)


func play_jetpack() -> void:
	_play(ANIM_JETPACK, BLEND_TIME_FAST, true)


func play_emote(emote_id: String) -> void:
	# Emote track names follow "emote_<id>" convention
	var anim_name: String = "emote_" + emote_id
	if anim_player.has_animation(anim_name):
		_play(anim_name, BLEND_TIME_SLOW, false, true)
		_lock(2.5)
	else:
		push_warning("[PlayerAnimator] Missing emote animation: %s" % anim_name)


# ── Private Helpers ────────────────────────────────────────────────────────────

## Play an animation with cross-fade.
## force_override: true skips lock check (used for land/dash interrupts).
func _play(anim: String, blend: float, loop: bool, force: bool = false) -> void:
	if _locked and not force:
		return
	if _current_state == anim and anim_player.is_playing():
		return

	# Gracefully fall back to idle if animation doesn't exist
	if not anim_player.has_animation(anim):
		if anim != ANIM_IDLE:
			_play(ANIM_IDLE, blend, true, force)
		return

	_current_state = anim
	anim_player.play(anim, blend)


func _lock(duration: float) -> void:
	_locked     = true
	_lock_timer = duration


func _on_animation_finished(anim_name: String) -> void:
	_locked = false
	# After a non-looping clip finishes, return to idle
	match anim_name:
		ANIM_JUMP, ANIM_DOUBLE_JUMP, ANIM_WALL_JUMP, ANIM_LAND, ANIM_LAND_HARD, ANIM_DASH:
			pass   # PlayerController will trigger the next state next frame
