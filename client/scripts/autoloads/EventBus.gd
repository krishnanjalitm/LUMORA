## EventBus — Decoupled Signal Relay
##
## Singleton (Autoload). A global message bus so systems can communicate
## without hard dependencies on each other's node paths.
##
## Pattern: fire-and-forget.  Any node can emit; any node can connect.
## Do NOT store persistent references through EventBus — use it only for
## one-shot notifications and state-change announcements.
##
## Naming convention:  noun_verb (e.g. player_died, match_started)

extends Node

## ── Application State ────────────────────────────────────────────────────────

signal state_changed(old_state: int, new_state: int)

## ── Player ───────────────────────────────────────────────────────────────────

signal player_spawned(player_id: int, spawn_position: Vector2)
signal player_died(player_id: int, killer_id: int, weapon_id: String)
signal player_respawned(player_id: int)
signal player_damaged(player_id: int, damage: float, source_id: int)
signal player_healed(player_id: int, amount: float)
signal player_level_up(player_id: int, new_level: int)
signal player_connected(player_id: int, display_name: String)
signal player_disconnected(player_id: int)

## ── Combat ────────────────────────────────────────────────────────────────────

signal projectile_fired(shooter_id: int, weapon_id: String, position: Vector2, direction: Vector2)
signal projectile_hit(projectile_id: int, target_id: int, impact_point: Vector2)
signal ability_activated(player_id: int, ability_id: String)
signal ultimate_charged(player_id: int, weapon_id: String)

## Phase 3 — Weapons & Combat
signal weapon_fired(shooter_id: int, weapon_id: int, attack_type: int, position: Vector2, direction: Vector2)
signal weapon_hit(shooter_id: int, target_id: int, weapon_id: int, damage: float, position: Vector2)
signal weapon_switched(player_id: int, weapon_id: int)
signal weapon_ultimate_activated(player_id: int, weapon_id: int)
signal status_effect_applied(target_id: int, effect_type: int, duration: float)
signal status_effect_removed(target_id: int, effect_type: int)
signal melee_hit(attacker_id: int, target_id: int, damage: float, position: Vector2)
signal player_killed(victim_id: int, killer_id: int, weapon_id: int)
signal damage_dealt(target_id: int, damage: float, is_critical: bool, position: Vector2)
signal ultimate_energy_changed(player_id: int, weapon_id: int, ratio: float)
signal health_changed(player_id: int, current_hp: float, max_hp: float)

## ── Match ─────────────────────────────────────────────────────────────────────

signal match_started(match_data: Dictionary)
signal match_ended(results: Dictionary)
signal score_updated(team_id: int, score: int)
signal objective_captured(team_id: int, objective_id: String)
signal kill_confirmed(killer_id: int, victim_id: int, weapon_id: String)

## ── UI ────────────────────────────────────────────────────────────────────────

signal hud_show_message(message: String, duration: float)
signal hud_show_kill_feed(killer_name: String, victim_name: String, weapon_id: String)
signal emote_played(player_id: int, emote_id: String)
signal quick_chat_sent(player_id: int, message_key: String)

## ── Progression ──────────────────────────────────────────────────────────────

signal xp_gained(player_id: int, amount: int, source: String)
signal coins_gained(player_id: int, amount: int)
signal crystals_gained(player_id: int, amount: int)
signal achievement_unlocked(player_id: int, achievement_id: String)
signal battle_pass_tier_up(player_id: int, new_tier: int)
signal mission_completed(player_id: int, mission_id: String)

## ── Networking ───────────────────────────────────────────────────────────────

signal server_connected
signal server_disconnected(reason: String)
signal server_error(error_code: int, message: String)
signal ping_updated(ping_ms: int)

## ── Audio ─────────────────────────────────────────────────────────────────────

signal music_track_change_requested(track_id: String)
signal sfx_play_requested(sfx_id: String, position: Vector2)

## ── Customization ────────────────────────────────────────────────────────────

signal avatar_updated(player_id: int)
signal cosmetic_equipped(player_id: int, slot: String, item_id: String)
signal cosmetic_purchased(item_id: String)
