## GameManager — Global State Machine
##
## Singleton (Autoload). Owns the top-level game state and acts as the
## single source of truth for the current phase of the application.
## All other systems query or mutate state through this node.
##
## States:
##   BOOT       → splash screens, asset pre-load
##   MAIN_MENU  → player is in the main menu
##   LOBBY      → player is in a lobby / matchmaking queue
##   LOADING    → loading a map
##   IN_GAME    → active match
##   RESULTS    → post-match results screen
##   SETTINGS   → settings overlay (can layer over any state)
##
## Usage:
##   GameManager.change_state(GameManager.State.IN_GAME)
##   GameManager.current_state  # read-only

extends Node

## ── Enums ────────────────────────────────────────────────────────────────────

enum State {
	BOOT,
	MAIN_MENU,
	LOBBY,
	LOADING,
	IN_GAME,
	RESULTS,
	SETTINGS,
}

enum GameMode {
	NONE,
	DUEL,            # 1v1
	DUO,             # 2v2
	TEAM,            # 4v4
	FREE_FOR_ALL,
	CAPTURE_THE_FLAG,
	KING_OF_THE_HILL,
	CRYSTAL_RUSH,
	COIN_RUSH,
	BOSS_RAID,
	TRAINING,
}

## ── Constants ─────────────────────────────────────────────────────────────────

const VERSION: String       = "0.1.0"
const MAX_PLAYERS: int      = 8
const MATCH_DURATION: float = 600.0   # 10 minutes hard cap

## ── Signals ──────────────────────────────────────────────────────────────────

signal state_changed(old_state: State, new_state: State)
signal game_mode_changed(mode: GameMode)
signal match_started(match_data: Dictionary)
signal match_ended(results: Dictionary)
signal player_joined(player_id: int)
signal player_left(player_id: int)

## ── Public Properties ─────────────────────────────────────────────────────────

var current_state: State   = State.BOOT:
	get:
		return current_state

var current_mode: GameMode = GameMode.NONE:
	get:
		return current_mode

var is_paused: bool        = false
var match_timer: float     = 0.0
var local_player_id: int   = -1

## ── Private Properties ────────────────────────────────────────────────────────

var _state_history: Array[State] = []
var _match_data: Dictionary       = {}

## ── Lifecycle ────────────────────────────────────────────────────────────────

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_transition_to(State.BOOT)


func _process(delta: float) -> void:
	if current_state == State.IN_GAME and not is_paused:
		match_timer += delta
		if match_timer >= MATCH_DURATION:
			_on_match_time_expired()

## ── Public API ───────────────────────────────────────────────────────────────

## Change the global game state. Emits state_changed signal.
func change_state(new_state: State) -> void:
	if new_state == current_state:
		return
	_transition_to(new_state)


## Start a new match with the supplied configuration.
## match_config keys:
##   mode       : GameMode
##   map_id     : String
##   players    : Array[int]  player IDs
##   is_ranked  : bool
func start_match(match_config: Dictionary) -> void:
	_match_data = match_config
	match_timer  = 0.0
	current_mode = match_config.get("mode", GameMode.FREE_FOR_ALL)

	game_mode_changed.emit(current_mode)
	match_started.emit(_match_data)
	change_state(State.LOADING)


## End the current match and return results.
func end_match(results: Dictionary) -> void:
	match_ended.emit(results)
	change_state(State.RESULTS)


## Pause / unpause the game. Works only during IN_GAME state.
func set_paused(value: bool) -> void:
	if current_state != State.IN_GAME:
		return
	is_paused = value
	get_tree().paused = value


## Return previous state (useful for SETTINGS overlay return).
func pop_state() -> void:
	if _state_history.size() < 2:
		return
	_state_history.pop_back()
	var previous: State = _state_history.back()
	_transition_to(previous, push: false)


## Get a copy of the current match metadata.
func get_match_data() -> Dictionary:
	return _match_data.duplicate()

## ── Private Helpers ──────────────────────────────────────────────────────────

func _transition_to(new_state: State, push: bool = true) -> void:
	var old_state: State = current_state
	current_state = new_state

	if push:
		_state_history.append(new_state)

	state_changed.emit(old_state, new_state)
	EventBus.state_changed.emit(old_state, new_state)

	if OS.is_debug_build():
		print("[GameManager] %s → %s" % [State.keys()[old_state], State.keys()[new_state]])


func _on_match_time_expired() -> void:
	end_match({"reason": "time_limit", "match_data": _match_data})
