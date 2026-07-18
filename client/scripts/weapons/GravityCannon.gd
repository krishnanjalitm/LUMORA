## GravityCannon — Slow, heavy gravity-manipulation weapon
##
## Element: Shadow
## Fantasy: A repurposed Aether reactor core that bends space.
##
## PRIMARY:   Gravity Ball — slow-moving heavy projectile that applies
##             minor knockback on direct hit and explodes after 0.4s delay
## SECONDARY: GRAVITY WELL — fires an anchored well that pulls all enemies
##             within 160px toward it for 2.5s, then collapses with a burst
## ULTIMATE:  SINGULARITY — massive implosion at cursor position.
##             Pulls all enemies toward center, then detonates for heavy dmg

class_name GravityCannon
extends WeaponBase

# ── Balance ────────────────────────────────────────────────────────────────────

const WEAPON_ID:         int   = 3   # WeaponID.GRAVITY_CANNON
const ELEMENT_ID:        int   = 7   # Element.SHADOW

const PRI_DAMAGE:        float = 35.0
const PRI_EXPLOSION:     float = 100.0
const PRI_SPEED:         float = 340.0
const PRI_LIFETIME:      float = 1.4

const SEC_PULL_RADIUS:   float = 160.0
const SEC_PULL_FORCE:    float = 280.0
const SEC_DURATION:      float = 2.5
const SEC_COLLAPSE_DMG:  float = 30.0
const SEC_SPEED:         float = 500.0

const ULT_RADIUS:        float = 240.0
const ULT_PULL_FORCE:    float = 600.0
const ULT_PULL_DURATION: float = 1.2
const ULT_DETONATE_DMG:  float = 80.0

const COL_PRIMARY:   Color = Color(0.5,  0.15, 0.75)
const COL_SECONDARY: Color = Color(0.35, 0.05, 0.6)
const COL_ULTIMATE:  Color = Color(0.7,  0.3,  1.0)

# ── Setup ──────────────────────────────────────────────────────────────────────

func _on_weapon_ready() -> void:
	weapon_name        = "Gravity Cannon"
	primary_cooldown   = 1.2
	secondary_cooldown = 4.0
	max_ammo           = -1


func get_weapon_id() -> int: return WEAPON_ID
func get_weapon_name() -> String: return "Gravity Cannon"
func get_element() -> int: return ELEMENT_ID


# ── Attacks ────────────────────────────────────────────────────────────────────

func _fire_primary() -> void:
	var dir: Vector2 = _aim_direction()
	_spawn_projectile({
		"damage":           PRI_DAMAGE,
		"speed":            PRI_SPEED,
		"direction":        dir,
		"lifetime":         PRI_LIFETIME,
		"pierce_count":     0,
		"gravity_scale":    0.05,
		"explosion_radius": PRI_EXPLOSION,
		"vfx_color":        COL_PRIMARY,
		"sfx_hit":          "sfx_gravity_impact",
		"can_crit":         false,
		"attack_type":      AttackType.PRIMARY,
	})
	EventBus.sfx_play_requested.emit("sfx_gravity_fire", _muzzle_pos())


func _fire_secondary() -> void:
	## Gravity Well — spawns a well node that pulls for SEC_DURATION
	if _owner_controller == null:
		return
	var target_pos: Vector2 = _owner_controller.get_global_mouse_position()
	_spawn_gravity_well(target_pos, SEC_PULL_RADIUS, SEC_PULL_FORCE,
		SEC_DURATION, SEC_COLLAPSE_DMG)
	EventBus.sfx_play_requested.emit("sfx_gravity_well", _muzzle_pos())


func _fire_ultimate() -> void:
	## Singularity — two-phase pull then detonate
	if _owner_controller == null:
		_is_firing_ultimate = false
		return
	var target_pos: Vector2 = _owner_controller.get_global_mouse_position()
	_start_singularity(target_pos)
	EventBus.sfx_play_requested.emit("sfx_gravity_ultimate", _muzzle_pos())


# ── Gravity Well Helpers ───────────────────────────────────────────────────────

func _spawn_gravity_well(pos: Vector2, radius: float, force: float,
		duration: float, collapse_dmg: float) -> void:
	# Pull all players in radius every frame for duration seconds
	var elapsed: float = 0.0
	while elapsed < duration:
		await get_tree().physics_frame
		var dt: float = get_physics_process_delta_time()
		elapsed += dt
		for player in get_tree().get_nodes_in_group("player"):
			if player is PlayerController:
				var pc := player as PlayerController
				if pc.peer_id == _get_owner_id():
					continue
				var to_well: Vector2 = pos - pc.global_position
				if to_well.length() < radius:
					var pull: Vector2 = to_well.normalized() * force * dt
					pc.velocity += pull

	# Collapse burst
	for player in get_tree().get_nodes_in_group("player"):
		if player is PlayerController:
			var pc := player as PlayerController
			if pc.peer_id == _get_owner_id():
				continue
			var dist: float = pc.global_position.distance_to(pos)
			if dist < radius * 0.6:
				var hs: HealthSystem = pc.get_node_or_null("HealthSystem")
				if hs:
					hs.take_damage(collapse_dmg, _get_owner_id(), WEAPON_ID, pos, false)
	EventBus.sfx_play_requested.emit("sfx_gravity_collapse", pos)


func _start_singularity(pos: Vector2) -> void:
	## Phase 1: pull
	var elapsed: float = 0.0
	while elapsed < ULT_PULL_DURATION:
		await get_tree().physics_frame
		var dt: float = get_physics_process_delta_time()
		elapsed += dt
		for player in get_tree().get_nodes_in_group("player"):
			if player is PlayerController:
				var pc := player as PlayerController
				if pc.peer_id == _get_owner_id():
					continue
				var to_center: Vector2 = pos - pc.global_position
				if to_center.length() < ULT_RADIUS:
					pc.velocity += to_center.normalized() * ULT_PULL_FORCE * dt

	## Phase 2: detonate
	for player in get_tree().get_nodes_in_group("player"):
		if player is PlayerController:
			var pc := player as PlayerController
			if pc.peer_id == _get_owner_id():
				continue
			var dist: float = pc.global_position.distance_to(pos)
			if dist < ULT_RADIUS:
				var falloff: float = 1.0 - (dist / ULT_RADIUS)
				var dmg:     float = ULT_DETONATE_DMG * falloff
				var hs: HealthSystem = pc.get_node_or_null("HealthSystem")
				if hs:
					hs.take_damage(dmg, _get_owner_id(), WEAPON_ID, pos, false)
				# Void Mark on hit
				var sem: StatusEffectManager = pc.get_node_or_null("StatusEffectManager")
				if sem:
					sem.apply(StatusEffect.new(StatusEffect.Type.VOID_MARK, 4.0, 1.4, _get_owner_id()))
				pc.velocity += (pc.global_position - pos).normalized() * 500.0 * falloff

	EventBus.sfx_play_requested.emit("sfx_singularity_detonate", pos)
	_is_firing_ultimate = false
