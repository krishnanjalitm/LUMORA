## TestLevel — Phase 2 Movement Test Initializer
##
## Bootstraps the test scene: binds camera to player, binds HUD to player,
## sets up respawn on fall-off, and provides keyboard shortcut to return to menu.
##
## This script is NOT a production game scene — it is a Phase 2 testing harness.

extends Node2D

# ── Node References ────────────────────────────────────────────────────────────

@onready var player:        PlayerController = $Player
@onready var camera:        LumoraCamera     = $LumoraCamera
@onready var hud:           MovementHUD      = $MovementHUD

## Y value below which the player is considered "fallen off"
const FALL_DEATH_Y: float = 700.0

## Spawn position
const SPAWN_POS: Vector2 = Vector2(0.0, 300.0)

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	# Bind camera to follow the player
	camera.set_target(player)
	camera.snap_to_target()

	# Bind HUD to player systems
	hud.bind_player(player)

	# Game state
	GameManager.change_state(GameManager.State.IN_GAME)

	if OS.is_debug_build():
		print("[TestLevel] Phase 2 movement test initialized.")
		print("[TestLevel] Controls: WASD/Arrows = move, Space/W = jump,")
		print("[TestLevel]           Shift = sprint, Shift(air) = dash,")
		print("[TestLevel]           E = grapple, Hold Space(air) = jetpack,")
		print("[TestLevel]           ESC = back to menu.")


func _process(_delta: float) -> void:
	# Respawn if fallen off the map
	if player.global_position.y > FALL_DEATH_Y:
		_respawn_player()

	# ESC → return to main menu (debug convenience)
	if Input.is_action_just_pressed("ui_cancel"):
		GameManager.change_state(GameManager.State.MAIN_MENU)


# ── Respawn ────────────────────────────────────────────────────────────────────

func _respawn_player() -> void:
	player.global_position = SPAWN_POS
	player.velocity        = Vector2.ZERO
	camera.snap_to_target()
	EventBus.player_respawned.emit(player.peer_id)

	if OS.is_debug_build():
		print("[TestLevel] Player respawned.")
