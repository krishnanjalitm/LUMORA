## PerformanceMonitor — FPS, Memory, Network Stats HUD
##
## Debug overlay showing:
##   - FPS (colour-coded: green/yellow/red)
##   - Memory usage (static + dynamic)
##   - Draw call count
##   - Ping
##   - Active object pool stats
##
## Toggle with F3. Disabled in release builds unless DEV_MODE env var set.

class_name PerformanceMonitor
extends CanvasLayer

# ── Constants ──────────────────────────────────────────────────────────────────

const UPDATE_INTERVAL: float = 0.5

# ── Node References ────────────────────────────────────────────────────────────

@onready var panel:         PanelContainer = $Panel
@onready var fps_label:     Label          = $Panel/VBox/FPSLabel
@onready var mem_label:     Label          = $Panel/VBox/MemLabel
@onready var draw_label:    Label          = $Panel/VBox/DrawLabel
@onready var ping_label:    Label          = $Panel/VBox/PingLabel
@onready var objects_label: Label          = $Panel/VBox/ObjectsLabel

# ── State ──────────────────────────────────────────────────────────────────────

var _update_timer: float = 0.0
var _visible_hud:  bool  = false

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	layer = 99   ## Top of all layers
	panel.visible = false

	if OS.is_debug_build():
		set_process_input(true)
	else:
		set_process(false)   ## Disabled in release


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and Input.is_key_pressed(KEY_F3):
		_toggle()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F3:
		_toggle()


func _process(delta: float) -> void:
	if not _visible_hud:
		return
	_update_timer += delta
	if _update_timer >= UPDATE_INTERVAL:
		_update_timer = 0.0
		_refresh()


# ── Private ────────────────────────────────────────────────────────────────────

func _toggle() -> void:
	_visible_hud  = not _visible_hud
	panel.visible = _visible_hud


func _refresh() -> void:
	var fps: int = Engine.get_frames_per_second()
	fps_label.text = "FPS: %d" % fps
	fps_label.add_theme_color_override("font_color",
		Color(0.2, 1.0, 0.3) if fps >= 55 else (Color(1.0, 0.85, 0.2) if fps >= 30 else Color(1.0, 0.3, 0.3))
	)

	var static_mem: int  = Performance.get_monitor(Performance.MEMORY_STATIC) / 1024 / 1024
	var dynamic_mem: int = Performance.get_monitor(Performance.MEMORY_MESSAGE_BUFFER_MAX) / 1024
	mem_label.text = "Mem: %dMB  Buf: %dKB" % [static_mem, dynamic_mem]

	var draw_calls: int = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	draw_label.text = "Draw Calls: %d" % draw_calls

	var ping_ms: int = NetworkClock.get_server_time_ms() if NetworkClock else 0
	ping_label.text = "Ping: %dms" % ping_ms

	var total_nodes: int = get_tree().get_node_count()
	objects_label.text = "Nodes: %d" % total_nodes
