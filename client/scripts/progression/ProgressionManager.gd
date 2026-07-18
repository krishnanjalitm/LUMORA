## ProgressionManager — XP, Levels, Rank, Battle Pass, Missions
##
## Autoload singleton for Phase 9.
## Listens to match events and awards:
##   - XP (match performance + bonus objectives)
##   - Coins (match completion)
##   - Battle Pass progress
##   - Mission progress updates
## Shows progression popups (level up, rank up, BP tier up).

class_name ProgressionManager
extends Node

# ── Constants ──────────────────────────────────────────────────────────────────

const BASE_XP_PER_MATCH:    int = 150
const XP_PER_KILL:          int = 35
const XP_WIN_BONUS:         int = 200
const COINS_PER_MATCH:      int = 100
const COINS_WIN_BONUS:      int = 50
const RANK_POINTS_WIN:      int = 25
const RANK_POINTS_LOSS:     int = -12

## XP thresholds per level (cumulative from level 1)
const XP_PER_LEVEL_BASE:    int = 500
const XP_PER_LEVEL_GROWTH:  int = 150   ## Added per level

# ── Signals ────────────────────────────────────────────────────────────────────

signal level_up_animation(new_level: int)
signal rank_up_animation(new_rank: String)
signal battle_pass_tier_animation(new_tier: int)
signal mission_complete_animation(mission_name: String)

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.match_ended.connect(_on_match_ended)
	EventBus.player_killed.connect(_on_kill)
	EventBus.damage_dealt.connect(_on_damage_dealt)


# ── Private: Match End Processing ─────────────────────────────────────────────

func _on_match_ended(results: Dictionary) -> void:
	var my_id: int      = PlayerData.player_id.hash()
	var is_winner: bool = results.get("winner_id", 0) == my_id or \
	                      my_id in results.get("winning_team", [])
	var kills: int      = results.get("kills", AICoach.get_session_stats().get("kills", 0))

	## XP calculation
	var xp_earned: int = BASE_XP_PER_MATCH + (kills * XP_PER_KILL)
	if is_winner:
		xp_earned += XP_WIN_BONUS

	## Coins
	var coins_earned: int = COINS_PER_MATCH
	if is_winner:
		coins_earned += COINS_WIN_BONUS

	## Apply
	var old_level: int = PlayerData.level
	PlayerData.add_xp(xp_earned, "match")
	PlayerData.add_coins(coins_earned)

	## Battle Pass
	_award_battle_pass_xp(xp_earned)

	## Rank points
	var rp_delta: int = RANK_POINTS_WIN if is_winner else RANK_POINTS_LOSS
	_update_rank_points(rp_delta)

	## Check level up
	if PlayerData.level > old_level:
		level_up_animation.emit(PlayerData.level)
		UIManager.show_toast("Level Up! You are now Level %d!" % PlayerData.level)

	## Sync to server
	NetworkManager.send_ws("progression", {
		"action":       "match_end",
		"xp_earned":    xp_earned,
		"coins_earned": coins_earned,
		"rp_delta":     rp_delta,
		"kills":        kills,
		"won":          is_winner,
	})


func _on_kill(victim_id: int, _killer_id: int, _weapon_id: int) -> void:
	## Handled per-match in _on_match_ended; live feedback handled by AICoach
	pass


func _on_damage_dealt(_target_id: int, _damage: float, _is_crit: bool, _pos: Vector2) -> void:
	pass


# ── Battle Pass ────────────────────────────────────────────────────────────────

func _award_battle_pass_xp(xp: int) -> void:
	if not PlayerData.is_loaded():
		return
	const XP_PER_TIER: int = 1000
	var total_bp_xp: int = (PlayerData.battle_pass_tier * XP_PER_TIER) + (xp / 2)
	var new_tier:    int  = total_bp_xp / XP_PER_TIER
	if new_tier > PlayerData.battle_pass_tier:
		PlayerData.battle_pass_tier = new_tier
		battle_pass_tier_animation.emit(new_tier)
		UIManager.show_toast("Battle Pass Tier %d Unlocked!" % new_tier)


# ── Rank Points ────────────────────────────────────────────────────────────────

func _update_rank_points(delta: int) -> void:
	var current: int = PlayerData.stats.get("rank_points", 0)
	var new_rp:  int = maxi(0, current + delta)
	var old_tier: String = _tier_name(current)
	var new_tier: String = _tier_name(new_rp)
	PlayerData.stats["rank_points"] = new_rp
	PlayerData.stats["rank_tier"]   = new_tier

	if new_tier != old_tier and delta > 0:
		rank_up_animation.emit(new_tier)
		UIManager.show_toast("Rank Up! You are now %s!" % new_tier)


func _tier_name(points: int) -> String:
	if points >= 5000: return "Lumora"
	if points >= 3500: return "Diamond"
	if points >= 2500: return "Platinum"
	if points >= 1500: return "Gold"
	if points >= 700:  return "Silver"
	if points >= 200:  return "Bronze"
	return "Unranked"
