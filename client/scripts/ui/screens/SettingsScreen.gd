## SettingsScreen — Game, Audio, Graphics, Controls, Account
##
## Tabs:
##   Gameplay    — language, chat filter, notifications
##   Audio       — master, music, SFX, voice sliders
##   Graphics    — quality preset, vsync, FPS cap, particles
##   Controls    — keyboard/mouse remap  (future)
##   Account     — logout, data deletion

class_name SettingsScreen
extends Control

# ── Node References ────────────────────────────────────────────────────────────

@onready var tab_bar:             TabContainer  = $Panel/Tabs
@onready var master_vol:          HSlider       = $Panel/Tabs/Audio/VBox/MasterRow/Slider
@onready var music_vol:           HSlider       = $Panel/Tabs/Audio/VBox/MusicRow/Slider
@onready var sfx_vol:             HSlider       = $Panel/Tabs/Audio/VBox/SFXRow/Slider
@onready var quality_option:      OptionButton  = $Panel/Tabs/Graphics/VBox/QualityRow/Select
@onready var vsync_check:         CheckBox      = $Panel/Tabs/Graphics/VBox/VSyncRow/Check
@onready var fps_cap_option:      OptionButton  = $Panel/Tabs/Graphics/VBox/FPSRow/Select
@onready var reduce_motion_check: CheckBox      = $Panel/Tabs/Graphics/VBox/MotionRow/Check
@onready var particles_check:     CheckBox      = $Panel/Tabs/Graphics/VBox/ParticlesRow/Check
@onready var chat_filter_check:   CheckBox      = $Panel/Tabs/Gameplay/VBox/ChatRow/Check
@onready var language_option:     OptionButton  = $Panel/Tabs/Gameplay/VBox/LangRow/Select
@onready var logout_btn:          AnimatedButton = $Panel/Tabs/Account/VBox/LogoutBtn
@onready var back_btn:            AnimatedButton = $Panel/BackBtn
@onready var apply_btn:           AnimatedButton = $Panel/ApplyBtn

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	back_btn.pressed.connect(UIManager.pop)
	apply_btn.pressed.connect(_apply_settings)
	logout_btn.pressed.connect(_on_logout)
	logout_btn.accent_color = Color(1.0, 0.35, 0.35)
	_populate_options()
	_load_current_settings()


func _setup(_data: Dictionary = {}) -> void:
	_load_current_settings()


# ── Private ────────────────────────────────────────────────────────────────────

func _populate_options() -> void:
	quality_option.add_item("Low")
	quality_option.add_item("Medium")
	quality_option.add_item("High")
	quality_option.add_item("Ultra")

	fps_cap_option.add_item("30 FPS")
	fps_cap_option.add_item("60 FPS")
	fps_cap_option.add_item("120 FPS")
	fps_cap_option.add_item("Unlimited")

	language_option.add_item("English")
	language_option.add_item("日本語")
	language_option.add_item("한국어")
	language_option.add_item("中文")
	language_option.add_item("Español")
	language_option.add_item("Português")


func _load_current_settings() -> void:
	master_vol.value  = SettingsManager.master_volume * 100.0
	music_vol.value   = SettingsManager.music_volume  * 100.0
	sfx_vol.value     = SettingsManager.sfx_volume    * 100.0

	quality_option.selected      = SettingsManager.graphics_quality
	vsync_check.button_pressed   = SettingsManager.vsync_enabled
	reduce_motion_check.button_pressed = SettingsManager.reduce_motion
	particles_check.button_pressed     = SettingsManager.particles_enabled

	master_vol.value_changed.connect(func(v): AudioManager.set_master_volume(v / 100.0))
	music_vol.value_changed.connect(func(v):  AudioManager.set_music_volume(v / 100.0))
	sfx_vol.value_changed.connect(func(v):    AudioManager.set_sfx_volume(v / 100.0))


func _apply_settings() -> void:
	SettingsManager.master_volume     = master_vol.value   / 100.0
	SettingsManager.music_volume      = music_vol.value    / 100.0
	SettingsManager.sfx_volume        = sfx_vol.value      / 100.0
	SettingsManager.graphics_quality  = quality_option.selected
	SettingsManager.vsync_enabled     = vsync_check.button_pressed
	SettingsManager.reduce_motion     = reduce_motion_check.button_pressed
	SettingsManager.particles_enabled = particles_check.button_pressed
	SettingsManager.save()
	UIManager.show_toast("Settings saved.")


func _on_logout() -> void:
	PlayerData.clear()
	NetworkManager.disconnect_ws()
	SceneManager.goto("res://scenes/ui/MainMenu.tscn")
