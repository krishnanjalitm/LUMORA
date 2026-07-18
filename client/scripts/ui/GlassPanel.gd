## GlassPanel — Reusable Glassmorphism Panel Component
##
## A Panel with animated gradient background, frosted-glass effect,
## subtle border glow, and optional title bar.
##
## Usage:
##   var panel := GlassPanel.new()
##   panel.set_title("Inventory")
##   panel.set_accent(Color(0.5, 0.7, 1.0))
##   add_child(panel)

class_name GlassPanel
extends PanelContainer

# ── Exported Properties ────────────────────────────────────────────────────────

@export var title_text:    String = ""        setget _set_title
@export var accent_color:  Color  = Color(0.4, 0.7, 1.0, 0.6)
@export var show_close_btn:bool   = false

# ── Signals ────────────────────────────────────────────────────────────────────

signal close_requested

# ── Node References ────────────────────────────────────────────────────────────

@onready var title_bar:    HBoxContainer = $VBox/TitleBar
@onready var title_label:  Label         = $VBox/TitleBar/TitleLabel
@onready var close_btn:    Button        = $VBox/TitleBar/CloseBtn
@onready var content_area: MarginContainer = $VBox/ContentArea

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	_apply_glass_style()

	title_label.text = title_text
	title_bar.visible = not title_text.is_empty()
	close_btn.visible = show_close_btn

	close_btn.pressed.connect(func(): close_requested.emit())

	# Entrance animation
	if not SettingsManager.reduce_motion:
		modulate.a = 0.0
		var t := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUINT)
		t.tween_property(self, "modulate:a", 1.0, 0.22)


# ── Public API ─────────────────────────────────────────────────────────────────

func set_title(text: String) -> void:
	title_text = text
	if is_inside_tree():
		title_label.text = text
		title_bar.visible = not text.is_empty()


func set_accent(color: Color) -> void:
	accent_color = color
	if is_inside_tree():
		_apply_glass_style()


## Return the content area so children can be added to the right container.
func get_content() -> MarginContainer:
	return content_area


# ── Private ────────────────────────────────────────────────────────────────────

func _set_title(value: String) -> void:
	title_text = value
	if is_inside_tree() and title_label:
		title_label.text = value
		title_bar.visible = not value.is_empty()


func _apply_glass_style() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color           = Color(0.04, 0.05, 0.12, 0.82)
	style.border_color       = accent_color
	style.border_width_left  = 1
	style.border_width_right = 1
	style.border_width_top   = 2
	style.border_width_bottom= 1
	style.corner_radius_top_left     = 12
	style.corner_radius_top_right    = 12
	style.corner_radius_bottom_left  = 12
	style.corner_radius_bottom_right = 12
	add_theme_stylebox_override("panel", style)
