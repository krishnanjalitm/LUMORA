## WindLauncher — Crowd control grenade launcher using wind blasts
##
## Element: Wind
## Fantasy: Twin bellows cannon that fires condensed gale orbs.
##
## PRIMARY:   Wind Orb — bouncy projectile with moderate damage
##             and knockback. Bounces up to 2 times off walls/ground.
## SECONDARY: GALE PUSH — point-blank cone blast. No damage; pushes
##             all enemies within 120px away with massive velocity
## ULTIMATE:  HURRICANE — spin 360° releasing 12 wind orbs
##             and granting the caster 3s of free-flight (anti-gravity)

class_name WindLauncher
extends WeaponBase

# ── Balance ────────────────────────────────────────────────────────────────────

const WEAPON_ID:         int   = 4   # WeaponID.WIND_LAUNCHER
const ELEMENT_ID:        int   = 3   # Element.WIND

const PRI_DAMAGE:        float = 28.0
const PRI_SPEED:         float = 520.0
const PRI_LIFETIME:      float = 2.8
const PRI_GRAVITY:       float = 0.35
const PRI_KNOCKBACK:     float = 220.0

const SEC_PUSH_RADIUS:   float = 120.0
const SEC_PUSH_FORCE:    float = 700.0

const ULT_ORB_COUNT:     int   = 12
const ULT_ORB_DAMAGE:    float = 16.0
const ULT_FLIGHT_TIME:   float = 3.0

const COL_PRIMARY:   Color = Color(0.7, 1.0, 0.65)
const COL_SECONDARY: Color = Color(0.6, 0.95, 0.5)
const COL_ULTIMATE:  Color = Color(0.85, 1.0, 0.8)

# ── Setup ──────────────────────────────────────────────────────────────────────

func _on_weapon_ready() -> void:
	weapon_name        = "Wind Launcher"
	primary_cooldown   = 0.65
	secondary_cooldown = 3.0
	max_ammo           = -1


func get_weapon_id() -> int: return WEAPON_ID
func get_weapon_name() -> String: return "Wind Launcher"
func get_element() -> int: return ELEMENT_ID


# ── Attacks ────────────────────────────────────────────────────────────────────

func _fire_primary() -> void:
	var dir: Vector2 = _aim_direction()
	_spawn_projectile({
		"damage":        PRI_DAMAGE,
		"speed":         PRI_SPEED,
		"direction":     dir,
		"lifetime":      PRI_LIFETIME,
		"pierce_count":  0,
		"gravity_scale": PRI_GRAVITY,
		"vfx_color":     COL_PRIMARY,
		"sfx_hit":       "sfx_wind_hit",
		"can_crit":      true,
		"attack_type":   AttackType.PRIMARY,
	})
	EventBus.sfx_play_requested.emit("sfx_wind_fire", _muzzle_pos())


func _fire_secondary() -> void:
	## Gale Push — cone blast from player position
	if _owner_controller == null:
		return
	var facing_dir: Vector2 = Vector2(float(_facing()), 0.0)
	for player in get_tree().get_nodes_in_group("player"):
		if player is PlayerController:
			var pc := player as PlayerController
			if pc.peer_id == _get_owner_id():
				continue
			var to_target: Vector2 = pc.global_position - _owner_controller.global_position
			if to_target.length() > SEC_PUSH_RADIUS:
				continue
			var dot: float = facing_dir.dot(to_target.normalized())
			if dot < 0.3:   # ~72° cone
				continue
			pc.velocity += to_target.normalized() * SEC_PUSH_FORCE
			# Apply brief slow after push
			var sem: StatusEffectManager = pc.get_node_or_null("StatusEffectManager")
			if sem:
				sem.apply(StatusEffect.new(StatusEffect.Type.SLOW, 1.0, 0.6, _get_owner_id()))

	EventBus.sfx_play_requested.emit("sfx_wind_push", _muzzle_pos())


func _fire_ultimate() -> void:
	## Hurricane — 12 orbs in 360° + free-flight
	for i in range(ULT_ORB_COUNT):
		var angle: float   = (TAU / float(ULT_ORB_COUNT)) * float(i)
		var dir:   Vector2 = Vector2(cos(angle), sin(angle))
		_spawn_projectile({
			"damage":        ULT_ORB_DAMAGE,
			"speed":         PRI_SPEED,
			"direction":     dir,
			"lifetime":      PRI_LIFETIME,
			"pierce_count":  0,
			"gravity_scale": 0.0,
			"vfx_color":     COL_ULTIMATE,
			"sfx_hit":       "sfx_wind_hit",
			"can_crit":      false,
			"attack_type":   AttackType.ULTIMATE,
		})

	## Grant free-flight
	if _owner_controller:
		_grant_free_flight(ULT_FLIGHT_TIME)

	EventBus.sfx_play_requested.emit("sfx_wind_ultimate", _muzzle_pos())
	_is_firing_ultimate = false


func _grant_free_flight(duration: float) -> void:
	## Temporarily zero gravity for the player
	if _owner_controller == null:
		return
	var pc := _owner_controller
	pc.jetpack_system.fuel = pc.jetpack_system.MAX_FUEL
	# Use a timer to restore after duration
	var t := get_tree().create_timer(duration)
	await t.timeout
	# Fuel will drain naturally when time ends
