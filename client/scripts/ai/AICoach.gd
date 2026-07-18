## AICoach — In-game AI Coaching & Analytics
##
## Tracks player combat statistics per session and generates
## actionable coaching tips after each match.
##
## Autoload singleton.

class_name AICoach
extends Node

# ── Signals ────────────────────────────────────────────────────────────────────

signal coaching_tip_ready(tip: String, category: String)
signal replay_highlight_found(timestamp: float, event: String)

# ── State ──────────────────────────────────────────────────────────────────────

var _session_stats: Dictionary = {
	"kills": 0, "deaths": 0, "damage_dealt": 0,
	"accuracy": 0.0, "shots_fired": 0, "shots_hit": 0,
	"deaths_by_weapon": {}, "best_kill_streak": 0,
	"playtime": 0.0, "ability_uses": 0, "healing": 0,
}
var _kill_streak:    int   = 0
var _match_active:   bool  = false

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.match_started.connect(_on_match_started)
	EventBus.match_ended.connect(_on_match_ended)
	EventBus.player_killed.connect(_on_player_killed)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.weapon_fired.connect(_on_weapon_fired)


func _process(delta: float) -> void:
	if _match_active:
		_session_stats["playtime"] += delta


# ── Public API ─────────────────────────────────────────────────────────────────

## Get current session statistics.
func get_session_stats() -> Dictionary:
	return _session_stats.duplicate()


## Request an AI coaching tip for the current session.
func request_coaching_tip() -> void:
	var tip := _generate_coaching_tip()
	coaching_tip_ready.emit(tip.text, tip.category)


## Reset session stats (new match).
func reset_session() -> void:
	_session_stats = {
		"kills": 0, "deaths": 0, "damage_dealt": 0,
		"accuracy": 0.0, "shots_fired": 0, "shots_hit": 0,
		"deaths_by_weapon": {}, "best_kill_streak": 0,
		"playtime": 0.0, "ability_uses": 0, "healing": 0,
	}
	_kill_streak  = 0
	_match_active = false


# ── Private ────────────────────────────────────────────────────────────────────

func _on_match_started(_data: Dictionary) -> void:
	reset_session()
	_match_active = true


func _on_match_ended(_results: Dictionary) -> void:
	_match_active = false
	_update_accuracy()
	request_coaching_tip()


func _on_player_killed(victim_id: int, _killer_id: int, weapon_id: int) -> void:
	if victim_id == PlayerData.player_id.hash():
		# We died
		_session_stats["deaths"] += 1
		_kill_streak = 0
		var w_key := str(weapon_id)
		_session_stats["deaths_by_weapon"][w_key] = _session_stats["deaths_by_weapon"].get(w_key, 0) + 1
	else:
		# We got a kill
		_session_stats["kills"] += 1
		_kill_streak += 1
		if _kill_streak > _session_stats["best_kill_streak"]:
			_session_stats["best_kill_streak"] = _kill_streak
			if _kill_streak >= 3:
				replay_highlight_found.emit(Time.get_unix_time_from_system(), "%d kill streak!" % _kill_streak)


func _on_damage_dealt(target_id: int, damage: float, _is_crit: bool, _pos: Vector2) -> void:
	if target_id != PlayerData.player_id.hash():
		_session_stats["damage_dealt"] += damage
		_session_stats["shots_hit"]    += 1


func _on_weapon_fired(_shooter_id: int, _weapon_id: int, _attack_type: int, _pos: Vector2, _dir: Vector2) -> void:
	_session_stats["shots_fired"] += 1


func _update_accuracy() -> void:
	var fired: int = _session_stats["shots_fired"]
	if fired > 0:
		_session_stats["accuracy"] = float(_session_stats["shots_hit"]) / float(fired)


func _generate_coaching_tip() -> Dictionary:
	var kills:    int   = _session_stats["kills"]
	var deaths:   int   = _session_stats["deaths"]
	var acc:      float = _session_stats["accuracy"]
	var kd:       float = float(kills) / float(max(1, deaths))

	var tips: Array[Dictionary] = []

	if acc < 0.25:
		tips.append({ "text": "Your accuracy was %.0f%%. Try short bursts over full-auto spraying." % (acc * 100.0), "category": "Aim" })
	elif acc > 0.6:
		tips.append({ "text": "Excellent accuracy at %.0f%%! Keep up the precise targeting." % (acc * 100.0), "category": "Aim" })

	if kd < 0.5:
		tips.append({ "text": "K/D of %.2f — try using cover more and engage only when you have advantage." % kd, "category": "Survival" })
	elif kd > 2.0:
		tips.append({ "text": "Great K/D of %.2f! You're playing efficiently." % kd, "category": "Performance" })

	if _session_stats["deaths_by_weapon"].size() > 0:
		var most_lethal: String = ""
		var most_count:  int    = 0
		for wid in _session_stats["deaths_by_weapon"]:
			if _session_stats["deaths_by_weapon"][wid] > most_count:
				most_count   = _session_stats["deaths_by_weapon"][wid]
				most_lethal  = wid
		if most_count >= 2:
			tips.append({ "text": "You died %d times to weapon #%s. Try staying mobile against that threat." % [most_count, most_lethal], "category": "Counter-play" })

	if _session_stats["ability_uses"] < 5 and _session_stats["playtime"] > 120.0:
		tips.append({ "text": "Use your jetpack and dash abilities more — they can make you very hard to hit!", "category": "Movement" })

	if tips.is_empty():
		tips.append({ "text": "Solid match! Keep practicing your movement and aim for continuous improvement.", "category": "General" })

	return tips[randi() % tips.size()]
