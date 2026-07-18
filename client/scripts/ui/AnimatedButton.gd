## AnimatedButton — Reusable Hover/Press Animated Button
##
## Extends Button with:
##   - Scale bounce on hover
##   - Colour flash on press
##   - Subtle glow border on focus
##   - Reduce-motion aware
##
## Usage:
##   var btn := AnimatedButton.new()
##   btn.text = "PLAY"
##   btn.pressed.connect(_on_play)

class_name AnimatedButton
extends Button

# ── Exported ───────────────────────────────────────────────────────────────────

@export var accent_color:   Color = Color(0.35, 0.65, 1.0, 1.0)
@export var hover_scale:    float = 1.06
@export var press_scale:    float = 0.95

# ── State ──────────────────────────────────────────────────────────────────────

var _base_scale: Vector2 = Vector2.ONE
var _tween:      Tween   = null

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	_base_scale = scale
	_apply_style()
	mouse_entered.connect(_on_hover_enter)
	mouse_exited.connect(_on_hover_exit)
	button_down.connect(_on_press)
	button_up.connect(_on_release)
	focus_entered.connect(_on_focus_enter)
	focus_exited.connect(_on_focus_exit)


# ── Style ──────────────────────────────────────────────────────────────────────

func _apply_style() -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color              = Color(0.08, 0.10, 0.20, 0.90)
	normal.border_color          = accent_color
	normal.border_width_left     = 1
	normal.border_width_right    = 1
	normal.border_width_top      = 1
	normal.border_width_bottom   = 2
	normal.corner_radius_top_left     = 8
	normal.corner_radius_top_right    = 8
	normal.corner_radius_bottom_left  = 8
	normal.corner_radius_bottom_right = 8
	add_theme_stylebox_override("normal", normal)

	var hover := normal.duplicate()
	hover.bg_color    = Color(0.14, 0.18, 0.34, 0.95)
	hover.border_color = accent_color.lightened(0.2)
	add_theme_stylebox_override("hover", hover)

	var pressed := normal.duplicate()
	pressed.bg_color  = accent_color.darkened(0.3)
	add_theme_stylebox_override("pressed", pressed)

	add_theme_color_override("font_color",         Color(0.9, 0.95, 1.0))
	add_theme_color_override("font_hover_color",   Color(1.0, 1.0, 1.0))
	add_theme_color_override("font_pressed_color", Color(0.7, 0.85, 1.0))
	add_theme_font_size_override("font_size", 15)


# ── Interaction ────────────────────────────────────────────────────────────────

func _on_hover_enter() -> void:
	if SettingsManager.reduce_motion:
		return
	_animate_scale(Vector2(hover_scale, hover_scale))
	AudioManager.play_ui_sfx("sfx_btn_hover")


func _on_hover_exit() -> void:
	if SettingsManager.reduce_motion:
		return
	_animate_scale(_base_scale)


func _on_press() -> void:
	if SettingsManager.reduce_motion:
		return
	_animate_scale(Vector2(press_scale, press_scale))
	AudioManager.play_ui_sfx("sfx_btn_click")


func _on_release() -> void:
	if SettingsManager.reduce_motion:
		return
	_animate_scale(Vector2(hover_scale, hover_scale))


func _on_focus_enter() -> void:
	pivot_offset = size / 2.0


func _on_focus_exit() -> void:
	_animate_scale(_base_scale)


# ── Private ────────────────────────────────────────────────────────────────────

func _animate_scale(target: Vector2) -> void:
	pivot_offset = size / 2.0
	if _tween:
		_tween.kill()
	_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_tween.tween_property(self, "scale", target, 0.18)
