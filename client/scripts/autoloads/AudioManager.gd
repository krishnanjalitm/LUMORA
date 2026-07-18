## AudioManager — Music & SFX Controller
##
## Singleton (Autoload). Manages all audio in LUMORA:
##   • Background music with crossfade
##   • Sound effects with positional audio
##   • Per-category volume control
##   • Audio bus routing
##
## Usage:
##   AudioManager.play_music("main_menu")
##   AudioManager.play_sfx("jump", player.global_position)
##   AudioManager.set_volume(AudioManager.Bus.MUSIC, 0.5)

extends Node

## ── Enums ────────────────────────────────────────────────────────────────────

enum Bus {
	MASTER,
	MUSIC,
	SFX,
	UI,
	VOICE,
}

## ── Constants ─────────────────────────────────────────────────────────────────

const MUSIC_CROSSFADE_DURATION: float = 2.0
const SFX_POOL_SIZE: int              = 32
const MAX_SIMULTANEOUS_SAME_SFX: int  = 4

const MUSIC_TRACKS: Dictionary = {
	"main_menu"    : "res://assets/audio/music/lumora_main_theme.ogg",
	"lobby"        : "res://assets/audio/music/lumora_lobby.ogg",
	"sky_temple"   : "res://assets/audio/music/map_sky_temple.ogg",
	"floating_castle": "res://assets/audio/music/map_floating_castle.ogg",
	"sakura_garden": "res://assets/audio/music/map_sakura_garden.ogg",
	"neon_tokyo"   : "res://assets/audio/music/map_neon_tokyo.ogg",
	"cyber_city"   : "res://assets/audio/music/map_cyber_city.ogg",
	"crystal_cave" : "res://assets/audio/music/map_crystal_cave.ogg",
	"moon_station" : "res://assets/audio/music/map_moon_station.ogg",
	"cloud_kingdom": "res://assets/audio/music/map_cloud_kingdom.ogg",
	"volcano_core" : "res://assets/audio/music/map_volcano_core.ogg",
	"aurora_forest": "res://assets/audio/music/map_aurora_forest.ogg",
	"results"      : "res://assets/audio/music/lumora_results.ogg",
}

## ── Private Properties ────────────────────────────────────────────────────────

var _music_player_a: AudioStreamPlayer
var _music_player_b: AudioStreamPlayer
var _active_music_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer2D] = []
var _sfx_usage_count: Dictionary          = {}   # sfx_id → active count
var _volumes: Dictionary                  = {}   # Bus → float (0–1)
var _crossfade_tween: Tween

## ── Lifecycle ────────────────────────────────────────────────────────────────

func _ready() -> void:
	_build_music_players()
	_build_sfx_pool()
	_load_volume_settings()
	EventBus.music_track_change_requested.connect(play_music)
	EventBus.sfx_play_requested.connect(play_sfx)


## ── Public API ───────────────────────────────────────────────────────────────

## Play a music track by ID with optional crossfade.
func play_music(track_id: String, crossfade: bool = true) -> void:
	if not MUSIC_TRACKS.has(track_id):
		push_warning("[AudioManager] Unknown track: %s" % track_id)
		return

	var path: String         = MUSIC_TRACKS[track_id]
	var stream: AudioStream  = load(path) if ResourceLoader.exists(path) else null
	if stream == null:
		push_warning("[AudioManager] Music file not found: %s" % path)
		return

	# If same track already playing, do nothing
	if _active_music_player and _active_music_player.stream == stream and _active_music_player.playing:
		return

	var inactive: AudioStreamPlayer = _get_inactive_music_player()
	inactive.stream  = stream
	inactive.volume_db = linear_to_db(0.0) if crossfade else linear_to_db(_volumes.get(Bus.MUSIC, 0.7))
	inactive.play()

	if crossfade and _active_music_player and _active_music_player.playing:
		_crossfade(inactive)
	else:
		_active_music_player = inactive
		inactive.volume_db   = linear_to_db(_volumes.get(Bus.MUSIC, 0.7))


## Play a 2D positional SFX.
func play_sfx(sfx_id: String, position: Vector2 = Vector2.ZERO) -> void:
	var path: String = "res://assets/audio/sfx/%s.ogg" % sfx_id
	if not ResourceLoader.exists(path):
		path = "res://assets/audio/sfx/%s.wav" % sfx_id
	if not ResourceLoader.exists(path):
		return   # Silently skip missing SFX during development

	var stream: AudioStream = load(path)
	if stream == null:
		return

	# Prevent audio spam
	var count: int = _sfx_usage_count.get(sfx_id, 0)
	if count >= MAX_SIMULTANEOUS_SAME_SFX:
		return

	var player: AudioStreamPlayer2D = _get_free_sfx_player()
	if player == null:
		return

	player.stream            = stream
	player.global_position   = position
	player.volume_db         = linear_to_db(_volumes.get(Bus.SFX, 0.8))
	player.play()
	_sfx_usage_count[sfx_id] = count + 1

	# Release player when done
	player.finished.connect(func():
		_sfx_usage_count[sfx_id] = maxi(_sfx_usage_count.get(sfx_id, 1) - 1, 0)
		player.stream = null
	, CONNECT_ONE_SHOT)


## Play a UI sound effect (non-positional).
func play_ui_sfx(sfx_id: String) -> void:
	play_sfx(sfx_id, Vector2.ZERO)


## Shorthand volume setters used by SettingsScreen
func set_master_volume(value: float) -> void:
	set_volume(Bus.MASTER, value)

func set_music_volume(value: float) -> void:
	set_volume(Bus.MUSIC, value)

func set_sfx_volume(value: float) -> void:
	set_volume(Bus.SFX, value)


## Set volume for a bus (0.0 to 1.0).
func set_volume(bus: Bus, value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	_volumes[bus] = value

	var bus_name: String = _bus_name(bus)
	var bus_idx: int     = AudioServer.get_bus_index(bus_name)
	if bus_idx >= 0:
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(value))

	SettingsManager.save_audio_settings(_volumes)


## Get volume for a bus (0.0 to 1.0).
func get_volume(bus: Bus) -> float:
	return _volumes.get(bus, 1.0)


## Stop all music immediately.
func stop_music() -> void:
	_music_player_a.stop()
	_music_player_b.stop()


## Stop all SFX.
func stop_all_sfx() -> void:
	for player in _sfx_pool:
		player.stop()
	_sfx_usage_count.clear()

## ── Private Helpers ──────────────────────────────────────────────────────────

func _build_music_players() -> void:
	_music_player_a       = AudioStreamPlayer.new()
	_music_player_b       = AudioStreamPlayer.new()
	_music_player_a.bus   = "Music"
	_music_player_b.bus   = "Music"
	_music_player_a.autoplay = false
	_music_player_b.autoplay = false
	add_child(_music_player_a)
	add_child(_music_player_b)
	_active_music_player = _music_player_a


func _build_sfx_pool() -> void:
	for i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer2D.new()
		p.bus           = "SFX"
		p.max_distance  = 1200.0
		p.attenuation   = 1.5
		add_child(p)
		_sfx_pool.append(p)


func _load_volume_settings() -> void:
	var saved: Dictionary = SettingsManager.load_audio_settings()
	for bus in Bus.values():
		var default_vol: float = 0.8 if bus == Bus.SFX else 0.7
		var vol: float = saved.get(_bus_name(bus), default_vol)
		set_volume(bus, vol)


func _get_inactive_music_player() -> AudioStreamPlayer:
	return _music_player_b if _active_music_player == _music_player_a else _music_player_a


func _get_free_sfx_player() -> AudioStreamPlayer2D:
	for p in _sfx_pool:
		if not p.playing:
			return p
	return null   # Pool exhausted


func _crossfade(new_player: AudioStreamPlayer) -> void:
	if _crossfade_tween:
		_crossfade_tween.kill()

	var old_player: AudioStreamPlayer = _active_music_player
	_active_music_player              = new_player
	var target_vol: float             = _volumes.get(Bus.MUSIC, 0.7)

	_crossfade_tween = create_tween().set_parallel(true)
	_crossfade_tween.tween_property(old_player, "volume_db", linear_to_db(0.0), MUSIC_CROSSFADE_DURATION)
	_crossfade_tween.tween_property(new_player, "volume_db", linear_to_db(target_vol), MUSIC_CROSSFADE_DURATION)
	_crossfade_tween.finished.connect(func(): old_player.stop(), CONNECT_ONE_SHOT)


func _bus_name(bus: Bus) -> String:
	match bus:
		Bus.MASTER: return "Master"
		Bus.MUSIC:  return "Music"
		Bus.SFX:    return "SFX"
		Bus.UI:     return "UI"
		Bus.VOICE:  return "Voice"
	return "Master"
