## SceneManager — Animated Scene Transitions
##
## Singleton (Autoload). Manages all scene changes with smooth
## anime-style transition animations (fade, wipe, flash).
##
## Usage:
##   SceneManager.goto("res://scenes/ui/MainMenu.tscn")
##   SceneManager.goto("res://scenes/game/GameSession.tscn", {"transition": "fade"})

extends Node

## ── Enums ────────────────────────────────────────────────────────────────────

enum Transition {
	FADE,
	FLASH,
	WIPE_LEFT,
	WIPE_RIGHT,
	CIRCLE,
}

## ── Constants ─────────────────────────────────────────────────────────────────

const TRANSITION_DURATION: float = 0.4   # seconds

## ── Signals ──────────────────────────────────────────────────────────────────

signal scene_loading_started(scene_path: String)
signal scene_loaded(scene_path: String)
signal transition_finished

## ── Private Properties ────────────────────────────────────────────────────────

var _current_scene_path: String = ""
var _is_transitioning: bool     = false
var _overlay: CanvasLayer
var _fade_rect: ColorRect
var _tween: Tween

## ── Lifecycle ────────────────────────────────────────────────────────────────

func _ready() -> void:
	_build_overlay()
	_current_scene_path = get_tree().current_scene.scene_file_path if get_tree().current_scene else ""

## ── Public API ───────────────────────────────────────────────────────────────

## Navigate to a scene by resource path.
## options:
##   transition : Transition (default: FADE)
##   data       : Dictionary  — passed to the new scene via _setup(data)
func goto(scene_path: String, options: Dictionary = {}) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true

	var transition: Transition = options.get("transition", Transition.FADE)
	var data: Dictionary       = options.get("data", {})

	scene_loading_started.emit(scene_path)

	await _transition_out(transition)
	await _swap_scene(scene_path, data)
	await _transition_in(transition)

	_is_transitioning = false
	_current_scene_path = scene_path
	scene_loaded.emit(scene_path)
	transition_finished.emit()


## Reload the current scene.
func reload(options: Dictionary = {}) -> void:
	goto(_current_scene_path, options)


## Get the file path of the currently active scene.
func current_scene() -> String:
	return _current_scene_path

## ── Private Helpers ──────────────────────────────────────────────────────────

func _build_overlay() -> void:
	_overlay   = CanvasLayer.new()
	_fade_rect = ColorRect.new()

	_overlay.layer = 100   # always on top
	_fade_rect.color         = Color.BLACK
	_fade_rect.modulate.a    = 0.0
	_fade_rect.anchor_right  = 1.0
	_fade_rect.anchor_bottom = 1.0
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_overlay.add_child(_fade_rect)
	add_child(_overlay)


func _transition_out(type: Transition) -> void:
	match type:
		Transition.FADE, Transition.CIRCLE, Transition.WIPE_LEFT, Transition.WIPE_RIGHT:
			_fade_rect.modulate.a = 0.0
			_tween = create_tween()
			_tween.tween_property(_fade_rect, "modulate:a", 1.0, TRANSITION_DURATION)
			await _tween.finished

		Transition.FLASH:
			_fade_rect.color     = Color.WHITE
			_fade_rect.modulate.a = 0.0
			_tween = create_tween()
			_tween.tween_property(_fade_rect, "modulate:a", 1.0, TRANSITION_DURATION * 0.5)
			await _tween.finished


func _swap_scene(scene_path: String, data: Dictionary) -> void:
	# Load the new scene (blocking for now; use ResourceLoader.load_threaded for large maps)
	var packed: PackedScene = load(scene_path)
	if packed == null:
		push_error("[SceneManager] Failed to load scene: %s" % scene_path)
		_is_transitioning = false
		return

	get_tree().current_scene.queue_free()
	await get_tree().process_frame

	var new_scene: Node = packed.instantiate()
	get_tree().root.add_child(new_scene)
	get_tree().current_scene = new_scene

	# Pass data to new scene if it has a _setup method
	if new_scene.has_method("_setup") and not data.is_empty():
		new_scene._setup(data)


func _transition_in(type: Transition) -> void:
	match type:
		Transition.FADE, Transition.CIRCLE, Transition.WIPE_LEFT, Transition.WIPE_RIGHT:
			_tween = create_tween()
			_tween.tween_property(_fade_rect, "modulate:a", 0.0, TRANSITION_DURATION)
			await _tween.finished

		Transition.FLASH:
			_fade_rect.color = Color.WHITE
			_tween = create_tween()
			_tween.tween_property(_fade_rect, "modulate:a", 0.0, TRANSITION_DURATION * 0.5)
			await _tween.finished
			_fade_rect.color = Color.BLACK
