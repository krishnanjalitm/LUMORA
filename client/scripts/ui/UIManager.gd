## UIManager — Screen Stack & Modal Overlay Orchestrator
##
## Autoload singleton for Phase 5.
## Manages a stack of UI screens with animated push/pop transitions.
## Each screen is a Control node loaded on demand and cached.
##
## Architecture:
##   LobbyHUD (always-on overlay)
##   ├── UIManager.root_layer  (CanvasLayer 10)
##   │   ├── [background dim rect]
##   │   └── [active_screen container]
##
## Usage:
##   UIManager.push("shop")          → slides in ShopScreen
##   UIManager.pop()                 → returns to previous
##   UIManager.replace("profile")    → replaces current (no back)
##   UIManager.show_toast("Saved!")  → brief notification

class_name UIManager
extends CanvasLayer

# ── Constants ──────────────────────────────────────────────────────────────────

const TRANSITION_DURATION: float = 0.28
const TOAST_DURATION:       float = 2.4

## Registry: screen_id → scene path
const SCREEN_REGISTRY: Dictionary = {
	"room_browser":  "res://scenes/ui/screens/RoomBrowserScreen.tscn",
	"friends":       "res://scenes/ui/screens/FriendsScreen.tscn",
	"profile":       "res://scenes/ui/screens/ProfileScreen.tscn",
	"inventory":     "res://scenes/ui/screens/InventoryScreen.tscn",
	"shop":          "res://scenes/ui/screens/ShopScreen.tscn",
	"battle_pass":   "res://scenes/ui/screens/BattlePassScreen.tscn",
	"achievements":  "res://scenes/ui/screens/AchievementsScreen.tscn",
	"leaderboard":   "res://scenes/ui/screens/LeaderboardScreen.tscn",
	"settings":      "res://scenes/ui/screens/SettingsScreen.tscn",
	"party":         "res://scenes/ui/screens/PartyScreen.tscn",
	"global_chat":   "res://scenes/ui/screens/GlobalChatScreen.tscn",
}

# ── Signals ────────────────────────────────────────────────────────────────────

signal screen_pushed(screen_id: String)
signal screen_popped(screen_id: String)
signal toast_shown(message: String)

# ── Node References ────────────────────────────────────────────────────────────

@onready var dim_rect:        ColorRect     = $DimRect
@onready var screen_container:Control       = $ScreenContainer
@onready var toast_label:     Label         = $Toast/ToastLabel
@onready var toast_panel:     PanelContainer = $Toast

# ── State ──────────────────────────────────────────────────────────────────────

var _stack:         Array[String] = []       ## Screen ID stack
var _cache:         Dictionary   = {}        ## screen_id → Control instance
var _active_screen: Control      = null
var _is_animating:  bool         = false
var _toast_tween:   Tween

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	layer = 10
	dim_rect.visible   = false
	toast_panel.visible = false
	dim_rect.gui_input.connect(_on_dim_clicked)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _stack.is_empty():
		pop()


# ── Public API ─────────────────────────────────────────────────────────────────

## Push a screen onto the stack (slides in from right).
func push(screen_id: String, data: Dictionary = {}) -> void:
	if _is_animating:
		return
	if screen_id == _stack.back():
		return

	var screen: Control = _get_or_load(screen_id)
	if screen == null:
		push_warning("[UIManager] Unknown screen: %s" % screen_id)
		return

	_stack.append(screen_id)
	_show_screen(screen, data, true)
	screen_pushed.emit(screen_id)


## Pop the top screen (slides out to right).
func pop() -> void:
	if _is_animating or _stack.is_empty():
		return
	var exiting_id: String = _stack.pop_back()
	_hide_active_screen()
	screen_popped.emit(exiting_id)

	if not _stack.is_empty():
		var prev_id: String  = _stack.back()
		var prev_screen: Control = _get_or_load(prev_id)
		if prev_screen:
			_show_screen(prev_screen, {}, false)


## Replace current screen without adding to stack.
func replace(screen_id: String, data: Dictionary = {}) -> void:
	if not _stack.is_empty():
		_stack.pop_back()
	push(screen_id, data)


## Close all screens.
func close_all() -> void:
	while not _stack.is_empty():
		pop()


## Show a brief toast notification.
func show_toast(message: String, duration: float = TOAST_DURATION) -> void:
	toast_label.text    = message
	toast_panel.visible = true
	toast_panel.modulate.a = 1.0

	if _toast_tween:
		_toast_tween.kill()

	_toast_tween = create_tween()
	_toast_tween.tween_interval(duration - 0.5)
	_toast_tween.tween_property(toast_panel, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(func(): toast_panel.visible = false)
	toast_shown.emit(message)


## Show/hide the dim background rect.
func set_dimmed(on: bool) -> void:
	dim_rect.visible = on


# ── Private ────────────────────────────────────────────────────────────────────

func _get_or_load(screen_id: String) -> Control:
	if _cache.has(screen_id):
		return _cache[screen_id]
	var path: String = SCREEN_REGISTRY.get(screen_id, "")
	if path.is_empty():
		return null
	var scene: PackedScene = load(path)
	if scene == null:
		return null
	var instance: Control = scene.instantiate()
	screen_container.add_child(instance)
	instance.visible = false
	_cache[screen_id] = instance
	return instance


func _show_screen(screen: Control, data: Dictionary, from_right: bool) -> void:
	if _active_screen and _active_screen != screen:
		_active_screen.visible = false

	screen.visible = true
	_active_screen  = screen
	dim_rect.visible = true

	if SettingsManager.reduce_motion:
		if screen.has_method("_setup"):
			screen._setup(data)
		return

	# Slide in from right or from left (pop)
	var start_x: float = 120.0 if from_right else -120.0
	screen.position.x  = start_x
	screen.modulate.a  = 0.0

	var tween := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUINT)
	tween.set_parallel(true)
	tween.tween_property(screen, "position:x", 0.0, TRANSITION_DURATION)
	tween.tween_property(screen, "modulate:a", 1.0, TRANSITION_DURATION)

	if screen.has_method("_setup") and not data.is_empty():
		screen._setup(data)


func _hide_active_screen() -> void:
	if _active_screen == null:
		return
	var exiting: Control = _active_screen
	_active_screen       = null

	if SettingsManager.reduce_motion:
		exiting.visible = false
		if _stack.is_empty():
			dim_rect.visible = false
		return

	_is_animating = true
	var tween := create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUINT)
	tween.set_parallel(true)
	tween.tween_property(exiting, "position:x", 120.0, TRANSITION_DURATION * 0.8)
	tween.tween_property(exiting, "modulate:a", 0.0,   TRANSITION_DURATION * 0.8)
	tween.finished.connect(func():
		exiting.visible = false
		_is_animating   = false
		if _stack.is_empty():
			dim_rect.visible = false
	, CONNECT_ONE_SHOT)


func _on_dim_clicked(_event: InputEvent) -> void:
	if not _stack.is_empty():
		pop()
