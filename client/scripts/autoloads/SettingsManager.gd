## SettingsManager — Graphics, Audio, Control Settings
##
## Singleton (Autoload). Persists and applies all user-configurable settings.
## Uses Godot's ConfigFile for local persistence (user://).
##
## Categories:
##   Graphics  — resolution, fullscreen, vsync, quality presets, FPS cap
##   Audio     — per-bus volumes
##   Controls  — key rebinding (pending Phase 2)
##   Gameplay  — crosshair style, HUD scale, accessibility options

extends Node

## ── Constants ─────────────────────────────────────────────────────────────────

const SETTINGS_FILE: String = "user://settings.cfg"

enum QualityPreset {
	LOW,
	MEDIUM,
	HIGH,
	ULTRA,
}

## ── Signals ──────────────────────────────────────────────────────────────────

signal settings_applied
signal graphics_changed
signal audio_changed

## ── Public Properties ─────────────────────────────────────────────────────────

# Graphics
var fullscreen: bool          = false
var vsync: bool               = true
var fps_cap: int              = 0        # 0 = unlimited
var quality_preset: QualityPreset = QualityPreset.HIGH
var show_fps: bool            = false
var screen_shake: bool        = true
var bloom_enabled: bool       = true
var particles_enabled: bool   = true
var hud_scale: float          = 1.0
var gamma: float              = 1.0

# Audio (saved as linear 0–1 values)
var volume_master: float      = 1.0
var volume_music: float       = 0.7
var volume_sfx: float         = 0.8
var volume_ui: float          = 0.9
var volume_voice: float       = 0.8

## Aliases used by SettingsScreen
var master_volume: float:
	get: return volume_master
	set(v): volume_master = v
var music_volume: float:
	get: return volume_music
	set(v): volume_music = v
var sfx_volume: float:
	get: return volume_sfx
	set(v): volume_sfx = v

## Alias for graphics_quality (int index)
var graphics_quality: int:
	get: return quality_preset
	set(v): quality_preset = v

## Alias for vsync_enabled
var vsync_enabled: bool:
	get: return vsync
	set(v): vsync = v

# Gameplay
var crosshair_style: int      = 0       # 0=default, 1=dot, 2=cross, 3=circle
var crosshair_color: Color    = Color.WHITE
var show_damage_numbers: bool = true
var show_kill_feed: bool      = true
var auto_sprint: bool         = false
var invert_y_axis: bool       = false

# Accessibility
var colorblind_mode: int      = 0       # 0=off, 1=protanopia, 2=deuteranopia, 3=tritanopia
var reduce_motion: bool       = false
var large_text: bool          = false

## ── Lifecycle ────────────────────────────────────────────────────────────────

func _ready() -> void:
	load_settings()
	apply_graphics_settings()

## ── Public API ───────────────────────────────────────────────────────────────

func apply_graphics_settings() -> void:
	# Fullscreen
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

	# VSync
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	)

	# FPS cap
	Engine.max_fps = fps_cap

	# Quality preset
	_apply_quality_preset(quality_preset)

	graphics_changed.emit()
	settings_applied.emit()


func save_audio_settings(volumes: Dictionary) -> void:
	var cfg := _load_cfg()
	for key in volumes:
		cfg.set_value("audio", key, volumes[key])
	cfg.save(SETTINGS_FILE)


func load_audio_settings() -> Dictionary:
	var cfg := _load_cfg()
	return {
		"Master" : cfg.get_value("audio", "Master", 1.0),
		"Music"  : cfg.get_value("audio", "Music",  0.7),
		"SFX"    : cfg.get_value("audio", "SFX",    0.8),
		"UI"     : cfg.get_value("audio", "UI",     0.9),
		"Voice"  : cfg.get_value("audio", "Voice",  0.8),
	}


## Shorthand used by SettingsScreen.
func save() -> void:
	save_settings()


func save_settings() -> void:
	var cfg := ConfigFile.new()

	# Graphics
	cfg.set_value("graphics", "fullscreen",         fullscreen)
	cfg.set_value("graphics", "vsync",              vsync)
	cfg.set_value("graphics", "fps_cap",            fps_cap)
	cfg.set_value("graphics", "quality_preset",     quality_preset)
	cfg.set_value("graphics", "show_fps",           show_fps)
	cfg.set_value("graphics", "screen_shake",       screen_shake)
	cfg.set_value("graphics", "bloom_enabled",      bloom_enabled)
	cfg.set_value("graphics", "particles_enabled",  particles_enabled)
	cfg.set_value("graphics", "hud_scale",          hud_scale)
	cfg.set_value("graphics", "gamma",              gamma)

	# Audio
	cfg.set_value("audio", "Master", volume_master)
	cfg.set_value("audio", "Music",  volume_music)
	cfg.set_value("audio", "SFX",    volume_sfx)
	cfg.set_value("audio", "UI",     volume_ui)
	cfg.set_value("audio", "Voice",  volume_voice)

	# Gameplay
	cfg.set_value("gameplay", "crosshair_style",       crosshair_style)
	cfg.set_value("gameplay", "crosshair_color",       crosshair_color)
	cfg.set_value("gameplay", "show_damage_numbers",   show_damage_numbers)
	cfg.set_value("gameplay", "show_kill_feed",        show_kill_feed)
	cfg.set_value("gameplay", "auto_sprint",           auto_sprint)
	cfg.set_value("gameplay", "invert_y_axis",         invert_y_axis)

	# Accessibility
	cfg.set_value("accessibility", "colorblind_mode",  colorblind_mode)
	cfg.set_value("accessibility", "reduce_motion",    reduce_motion)
	cfg.set_value("accessibility", "large_text",       large_text)

	cfg.save(SETTINGS_FILE)


func load_settings() -> void:
	var cfg := _load_cfg()

	fullscreen         = cfg.get_value("graphics", "fullscreen",          false)
	vsync              = cfg.get_value("graphics", "vsync",               true)
	fps_cap            = cfg.get_value("graphics", "fps_cap",             0)
	quality_preset     = cfg.get_value("graphics", "quality_preset",      QualityPreset.HIGH)
	show_fps           = cfg.get_value("graphics", "show_fps",            false)
	screen_shake       = cfg.get_value("graphics", "screen_shake",        true)
	bloom_enabled      = cfg.get_value("graphics", "bloom_enabled",       true)
	particles_enabled  = cfg.get_value("graphics", "particles_enabled",   true)
	hud_scale          = cfg.get_value("graphics", "hud_scale",           1.0)
	gamma              = cfg.get_value("graphics", "gamma",               1.0)

	volume_master      = cfg.get_value("audio", "Master",  1.0)
	volume_music       = cfg.get_value("audio", "Music",   0.7)
	volume_sfx         = cfg.get_value("audio", "SFX",     0.8)
	volume_ui          = cfg.get_value("audio", "UI",      0.9)
	volume_voice       = cfg.get_value("audio", "Voice",   0.8)

	crosshair_style    = cfg.get_value("gameplay", "crosshair_style",     0)
	crosshair_color    = cfg.get_value("gameplay", "crosshair_color",     Color.WHITE)
	show_damage_numbers = cfg.get_value("gameplay", "show_damage_numbers",true)
	show_kill_feed     = cfg.get_value("gameplay", "show_kill_feed",      true)
	auto_sprint        = cfg.get_value("gameplay", "auto_sprint",         false)
	invert_y_axis      = cfg.get_value("gameplay", "invert_y_axis",       false)

	colorblind_mode    = cfg.get_value("accessibility", "colorblind_mode", 0)
	reduce_motion      = cfg.get_value("accessibility", "reduce_motion",   false)
	large_text         = cfg.get_value("accessibility", "large_text",      false)

## ── Private ───────────────────────────────────────────────────────────────────

func _load_cfg() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_FILE)   # OK to ignore error (file may not exist yet)
	return cfg


func _apply_quality_preset(preset: QualityPreset) -> void:
	match preset:
		QualityPreset.LOW:
			RenderingServer.environment_set_ssao_quality(
				RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, false, 0.5, 2, 0.0, 0.0
			)
		QualityPreset.MEDIUM:
			pass   # defaults
		QualityPreset.HIGH:
			pass   # bloom + particles handled per-scene
		QualityPreset.ULTRA:
			pass   # enable all post-processing
