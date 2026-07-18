## LobbyWorld — Sky Island Lobby Environment Controller
##
## Manages the lobby as a living, explorable 3D-ish 2D sky island.
## Orchestrates: day/night cycle, cloud layers, NPC spawning,
## portal activation, player spawning, and presence replicas.

class_name LobbyWorld
extends Node2D

# ── Constants ──────────────────────────────────────────────────────────────────

const LOBBY_PLAYER_SCENE: String = "res://scenes/lobby/LobbyPlayer.tscn"
const LOBBY_NPC_SCENE:    String = "res://scenes/lobby/LobbyNPC.tscn"
const LOBBY_REPLICA_SCENE:String = "res://scenes/lobby/LobbyPlayerReplica.tscn"

## NPC spawn positions and their dialogue/roles
const NPC_CONFIGS: Array[Dictionary] = [
	{ "pos": Vector2(-380, 260), "role": "shop_keeper",   "name": "Lyra",     "hint": "SHOP" },
	{ "pos": Vector2(-120, 260), "role": "quest_giver",   "name": "Kael",     "hint": "MISSIONS" },
	{ "pos": Vector2(120,  260), "role": "trainer",       "name": "Sera",     "hint": "TRAINING" },
	{ "pos": Vector2(380,  260), "role": "archivist",     "name": "Vex",      "hint": "LEADERBOARD" },
]

## Portal positions + destinations
const PORTAL_CONFIGS: Array[Dictionary] = [
	{ "pos": Vector2(-560, 200), "screen": "room_browser",  "label": "PLAY",        "color": Color(0.4, 0.8, 1.0) },
	{ "pos": Vector2(-280, 160), "screen": "battle_pass",   "label": "BATTLE PASS", "color": Color(1.0, 0.8, 0.2) },
	{ "pos": Vector2( 280, 160), "screen": "inventory",     "label": "INVENTORY",   "color": Color(0.7, 0.5, 1.0) },
	{ "pos": Vector2( 560, 200), "screen": "friends",       "label": "FRIENDS",     "color": Color(0.4, 1.0, 0.6) },
]

# ── Node References ────────────────────────────────────────────────────────────

@onready var day_night:         DayNightCycle      = $DayNightCycle
@onready var cloud_system:      CloudSystem        = $CloudSystem
@onready var player_spawn:      Marker2D           = $PlayerSpawn
@onready var replica_container: Node2D             = $Replicas
@onready var npc_container:     Node2D             = $NPCs
@onready var portal_container:  Node2D             = $Portals
@onready var parallax:          ParallaxBackground = $ParallaxBackground
@onready var lobby_hud:         LobbyHUD           = $LobbyHUD
@onready var camera:            LumoraCamera       = $LumoraCamera

# ── State ──────────────────────────────────────────────────────────────────────

var _lobby_player: LobbyPlayer     = null
var _replicas:     Dictionary      = {}   ## player_id → LobbyPlayerReplica
var _npcs:         Array[Node]     = []

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	GameManager.change_state(GameManager.State.MAIN_MENU)
	_spawn_lobby_player()
	_spawn_npcs()
	_spawn_portals()
	_connect_presence()
	AudioManager.play_music("lobby")
	LobbyPresenceManager.enter_lobby()


func _process(_delta: float) -> void:
	if _lobby_player:
		LobbyPresenceManager.update_position(_lobby_player.global_position)


# ── Player ─────────────────────────────────────────────────────────────────────

func _spawn_lobby_player() -> void:
	var scene: PackedScene = load(LOBBY_PLAYER_SCENE)
	if scene == null:
		push_error("[LobbyWorld] LobbyPlayer scene missing")
		return
	_lobby_player = scene.instantiate()
	_lobby_player.global_position = player_spawn.global_position
	add_child(_lobby_player)
	camera.set_target(_lobby_player)
	camera.snap_to_target()
	lobby_hud.bind_lobby_player(_lobby_player)


# ── NPCs ───────────────────────────────────────────────────────────────────────

func _spawn_npcs() -> void:
	var scene: PackedScene = load(LOBBY_NPC_SCENE)
	if scene == null:
		return
	for cfg in NPC_CONFIGS:
		var npc: LobbyNPC = scene.instantiate()
		npc.global_position = cfg.pos
		npc.setup(cfg.role, cfg.name, cfg.hint)
		npc.interacted.connect(_on_npc_interact.bind(cfg))
		npc_container.add_child(npc)
		_npcs.append(npc)


# ── Portals ────────────────────────────────────────────────────────────────────

func _spawn_portals() -> void:
	for cfg in PORTAL_CONFIGS:
		var portal := LobbyPortal.new()
		portal.global_position = cfg.pos
		portal.setup(cfg.screen, cfg.label, cfg.color)
		portal.activated.connect(_on_portal_activated.bind(cfg.screen))
		portal_container.add_child(portal)


# ── Presence Replicas ──────────────────────────────────────────────────────────

func _connect_presence() -> void:
	LobbyPresenceManager.player_entered_lobby.connect(_on_player_entered)
	LobbyPresenceManager.player_left_lobby.connect(_on_player_left)
	LobbyPresenceManager.player_moved.connect(_on_player_moved)
	LobbyPresenceManager.player_emoted.connect(_on_player_emoted)


func _on_player_entered(info: Dictionary) -> void:
	if info.id == PlayerData.player_id:
		return
	var scene: PackedScene = load(LOBBY_REPLICA_SCENE)
	if scene == null:
		return
	var replica: LobbyPlayerReplica = scene.instantiate()
	replica.setup(info)
	replica_container.add_child(replica)
	_replicas[info.id] = replica


func _on_player_left(player_id: String) -> void:
	if _replicas.has(player_id):
		_replicas[player_id].queue_free()
		_replicas.erase(player_id)


func _on_player_moved(player_id: String, pos: Vector2) -> void:
	if _replicas.has(player_id):
		_replicas[player_id].move_to(pos)


func _on_player_emoted(player_id: String, emote_id: String) -> void:
	if _replicas.has(player_id):
		_replicas[player_id].play_emote(emote_id)


# ── Interactions ───────────────────────────────────────────────────────────────

func _on_npc_interact(cfg: Dictionary) -> void:
	## NPCs open related screens
	match cfg.role:
		"shop_keeper":  UIManager.push("shop")
		"quest_giver":  UIManager.push("achievements")
		"trainer":      SceneManager.goto("res://scenes/levels/TestLevel.tscn")
		"archivist":    UIManager.push("leaderboard")


func _on_portal_activated(screen_id: String) -> void:
	if screen_id == "room_browser":
		UIManager.push("room_browser")
	else:
		UIManager.push(screen_id)
