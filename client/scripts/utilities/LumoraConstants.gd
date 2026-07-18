## LumoraConstants — Global Constants & Enumerations
##
## Shared across ALL scripts. Import with:
##   const C = preload("res://scripts/utilities/LumoraConstants.gd")
##
## Never place game logic here — constants and pure enums only.

extends RefCounted

## ── Layers (must match project.godot layer_names) ────────────────────────────

const LAYER_WORLD:      int = 1
const LAYER_PLAYER:     int = 2
const LAYER_ENEMY:      int = 4
const LAYER_PROJECTILE: int = 8
const LAYER_PICKUP:     int = 16
const LAYER_PLATFORM:   int = 32
const LAYER_TRIGGER:    int = 64

## ── Tags (for group-based queries) ───────────────────────────────────────────

const TAG_PLAYER:       String = "player"
const TAG_BOT:          String = "bot"
const TAG_PROJECTILE:   String = "projectile"
const TAG_PICKUP:       String = "pickup"
const TAG_PLATFORM:     String = "platform"
const TAG_HAZARD:       String = "hazard"

## ── Gameplay Values ───────────────────────────────────────────────────────────

const GRAVITY:              float = 980.0
const MAX_FALL_SPEED:       float = 1800.0
const DEFAULT_MAX_HEALTH:   float = 100.0
const RESPAWN_DURATION:     float = 3.0
const INVINCIBILITY_FRAMES: float = 1.5   # seconds after respawn

## ── Movement ──────────────────────────────────────────────────────────────────

const WALK_SPEED:           float = 220.0
const SPRINT_SPEED:         float = 380.0
const AIR_SPEED:            float = 260.0
const JUMP_VELOCITY:        float = -580.0
const DOUBLE_JUMP_VELOCITY: float = -520.0
const WALL_JUMP_VELOCITY:   Vector2 = Vector2(280.0, -520.0)
const WALL_SLIDE_SPEED:     float = 80.0
const DASH_SPEED:           float = 700.0
const DASH_DURATION:        float = 0.18
const DASH_COOLDOWN:        float = 0.9
const COYOTE_TIME:          float = 0.12   # Grace window after leaving a platform
const JUMP_BUFFER:          float = 0.10   # Pre-press buffer
const AIR_FRICTION:         float = 0.85
const GROUND_FRICTION:      float = 0.0    # Explicit deceleration applied in controller

## ── Weapons ───────────────────────────────────────────────────────────────────

enum WeaponID {
	ENERGY_RIFLE,
	ARC_BOW,
	PHOTON_BLADE,
	GRAVITY_CANNON,
	WIND_LAUNCHER,
	ICE_BLASTER,
	FLAME_CANNON,
	VOID_SPEAR,
}

enum Element {
	NONE,
	FIRE,
	WATER,
	WIND,
	LIGHTNING,
	ICE,
	NATURE,
	SHADOW,
	LIGHT,
}

const ELEMENT_COLORS: Dictionary = {
	Element.NONE      : Color(1.0, 1.0, 1.0),
	Element.FIRE      : Color(1.0, 0.35, 0.1),
	Element.WATER     : Color(0.15, 0.6,  1.0),
	Element.WIND      : Color(0.7,  1.0,  0.7),
	Element.LIGHTNING : Color(1.0,  0.95, 0.1),
	Element.ICE       : Color(0.6,  0.95, 1.0),
	Element.NATURE    : Color(0.3,  0.85, 0.3),
	Element.SHADOW    : Color(0.5,  0.2,  0.7),
	Element.LIGHT     : Color(1.0,  0.98, 0.88),
}

## ── Progression ───────────────────────────────────────────────────────────────

const MAX_LEVEL:                int   = 100
const XP_BASE:                  int   = 1000
const XP_PER_LEVEL_INCREMENT:   int   = 150
const XP_KILL:                  int   = 50
const XP_WIN:                   int   = 150
const XP_LOSS:                  int   = 60
const XP_OBJECTIVE:             int   = 75
const COINS_WIN:                int   = 100
const COINS_LOSS:               int   = 40
const BATTLE_PASS_TIERS:        int   = 100

## ── Map IDs ───────────────────────────────────────────────────────────────────

enum MapID {
	SKY_TEMPLE,
	FLOATING_CASTLE,
	SAKURA_GARDEN,
	NEON_TOKYO,
	CYBER_CITY,
	CRYSTAL_CAVE,
	MOON_STATION,
	CLOUD_KINGDOM,
	VOLCANO_CORE,
	AURORA_FOREST,
}

const MAP_NAMES: Dictionary = {
	MapID.SKY_TEMPLE      : "Sky Temple",
	MapID.FLOATING_CASTLE : "Floating Castle",
	MapID.SAKURA_GARDEN   : "Sakura Garden",
	MapID.NEON_TOKYO      : "Neon Tokyo",
	MapID.CYBER_CITY      : "Cyber City",
	MapID.CRYSTAL_CAVE    : "Crystal Cave",
	MapID.MOON_STATION    : "Moon Station",
	MapID.CLOUD_KINGDOM   : "Cloud Kingdom",
	MapID.VOLCANO_CORE    : "Volcano Core",
	MapID.AURORA_FOREST   : "Aurora Forest",
}

## ── Rank Tiers ────────────────────────────────────────────────────────────────

const RANK_TIERS: Array[String] = [
	"Unranked", "Bronze I", "Bronze II", "Bronze III",
	"Silver I", "Silver II", "Silver III",
	"Gold I", "Gold II", "Gold III",
	"Platinum I", "Platinum II", "Platinum III",
	"Diamond I", "Diamond II", "Diamond III",
	"Lumora Guardian",
]

## ── UI ────────────────────────────────────────────────────────────────────────

const HUD_KILL_FEED_DURATION: float = 4.0
const HUD_DAMAGE_NUMBER_DURATION: float = 0.8
const LOBBY_COUNTDOWN_SECONDS: int  = 5
const MATCH_WARMUP_SECONDS: int     = 3

## ── Network ───────────────────────────────────────────────────────────────────

const SERVER_TICK_RATE:   int   = 60
const CLIENT_SEND_RATE:   int   = 20
const MAX_PING_MS:        int   = 300   # Kick threshold
const PREDICTION_BUFFER:  int   = 8    # Snapshots kept for reconciliation
