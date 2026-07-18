## FlameCannon — High damage close-range fire weapon
##
## Element: Fire
## Fantasy: A volcanic Aether core cannon channelling magma energy.
##
## PRIMARY:   Flame Burst — short-range cone of fire particles (hitscan-like)
##             that applies Burn DoT to all targets in a 90px arc
## SECONDARY: MOLTEN SHOT — charged magma ball with large explosion radius.
##             Hold to increase charge (up to 1.2s) for bigger explosion
## ULTIMATE:  INFERNO — 3s wall of fire placed at cursor. Any enemy touching
##             it takes rapid Burn ticks and receives 2× burn magnitude

class_name FlameCannon
extends WeaponBase

# ── Balance ────────────────────────────────────────────────────────────────────

const WEAPON_ID:          int   = 6   # WeaponID.FLAME_CANNON
const ELEMENT_ID:         int   = 1   # Element.FIRE

const PRI_DAMAGE:         float = 18.0
const PRI_RANGE:          float = 90.0
const PRI_ARC_HALF_DEG:   float = 25.0
const PRI_BURN_DURATION:  float = 2.5
const PRI_BURN_DPS:       float = 8.0    # Per 0.5s tick → 4 dmg/tick

const SEC_MIN_EXPLOSION:  float = 60.0
const SEC_MAX_EXPLOSION:  float = 130.0
const SEC_MIN_DAMAGE:     float = 30.0
const SEC_MAX_DAMAGE:     float = 65.0
const SEC_CHARGE_TIME:    float = 1.2
const SEC_SPEED:          float = 400.0

const ULT_WALL_DURATION:  float = 3.0
const ULT_WALL_WIDTH:     float = 160.0
const ULT_WALL_HEIGHT:    float = 200.0
const ULT_BURN_DPS:       float = 18.0   # Per 0.5s inside wall

const COL_PRIMARY:   Color = Color(1.0, 0.4,  0.05)
const COL_SECONDARY: Color = Color(1.0, 0.6,  0.1)
const COL_ULTIMATE:  Color = Color(1.0, 0.25, 0.0)

# ── State ──────────────────────────────────────────────────────────────────────

var _charge_timer:   float = 0.0
var _is_charging:    bool  = false

# ── Setup ──────────────────────────────────────────────────────────────────────

func _on_weapon_ready() -> void:
	weapon_name        = "Flame Cannon"
	primary_cooldown   = 0.22
	secondary_cooldown = 2.8
	max_ammo           = -1


func _on_weapon_process(delta: float) -> void:
	if _is_charging:
		_charge_timer = min(_charge_timer + delta, SEC_CHARGE_TIME)


func get_weapon_id() -> int: return WEAPON_ID
func get_weapon_name() -> String: return "Flame Cannon"
func get_element() -> int: return ELEMENT_ID


# ── Attacks ────────────────────────────────────────────────────────────────────

func _fire_primary() -> void:
	## Arc hitscan — check all players within range and arc
	if _owner_controller == null:
		return
	var origin:  Vector2 = _muzzle_pos()
	var facing:  Vector2 = Vector2(float(_facing()), 0.0)
	var hit_any: bool    = false

	for player in get_tree().get_nodes_in_group("player"):
		if not (player is PlayerController):
			continue
		var pc := player as PlayerController
		if pc.peer_id == _get_owner_id():
			continue
		var to_target: Vector2 = pc.global_position - origin
		if to_target.length() > PRI_RANGE:
			continue
		var angle_deg: float = rad_to_deg(facing.angle_to(to_target.normalized()))
		if abs(angle_deg) > PRI_ARC_HALF_DEG:
			continue
		# In range and arc — deal damage + burn
		var hs: HealthSystem = pc.get_node_or_null("HealthSystem")
		if hs:
			hs.take_damage(PRI_DAMAGE, _get_owner_id(), WEAPON_ID, pc.global_position, true)
		var sem: StatusEffectManager = pc.get_node_or_null("StatusEffectManager")
		if sem:
			sem.apply(StatusEffect.new(StatusEffect.Type.BURN,
				PRI_BURN_DURATION, PRI_BURN_DPS, _get_owner_id()))
		EventBus.melee_hit.emit(_get_owner_id(), pc.peer_id, PRI_DAMAGE, pc.global_position)
		hit_any = true

	var sfx: String = "sfx_flame_hit" if hit_any else "sfx_flame_fire"
	EventBus.sfx_play_requested.emit(sfx, origin)
	vfx_muzzle.restart()


func _fire_secondary() -> void:
	## Molten shot — use accumulated charge
	var ratio:  float = clamp(_charge_timer / SEC_CHARGE_TIME, 0.1, 1.0)
	var explo:  float = lerp(SEC_MIN_EXPLOSION, SEC_MAX_EXPLOSION, ratio)
	var damage: float = lerp(SEC_MIN_DAMAGE, SEC_MAX_DAMAGE, ratio)
	_charge_timer = 0.0
	_is_charging  = false

	var dir: Vector2 = _aim_direction()
	_spawn_projectile({
		"damage":           damage,
		"speed":            SEC_SPEED,
		"direction":        dir,
		"lifetime":         2.0,
		"pierce_count":     0,
		"gravity_scale":    0.3,
		"explosion_radius": explo,
		"status_type":      StatusEffect.Type.BURN,
		"status_duration":  PRI_BURN_DURATION,
		"status_magnitude": PRI_BURN_DPS,
		"vfx_color":        COL_SECONDARY,
		"sfx_hit":          "sfx_molten_impact",
		"can_crit":         false,
		"attack_type":      AttackType.SECONDARY,
	})
	EventBus.sfx_play_requested.emit("sfx_molten_fire", _muzzle_pos())


func _fire_ultimate() -> void:
	if _owner_controller == null:
		_is_firing_ultimate = false
		return
	var wall_pos: Vector2 = _owner_controller.get_global_mouse_position()
	_spawn_flame_wall(wall_pos)
	EventBus.sfx_play_requested.emit("sfx_inferno_start", _muzzle_pos())


# ── Helpers ────────────────────────────────────────────────────────────────────

func _spawn_flame_wall(pos: Vector2) -> void:
	## Temporary Area2D that applies Burn to any player inside
	var wall_area := Area2D.new()
	var shape     := CollisionShape2D.new()
	var rect      := RectangleShape2D.new()
	rect.size = Vector2(ULT_WALL_WIDTH, ULT_WALL_HEIGHT)
	shape.shape = rect
	wall_area.add_child(shape)
	wall_area.collision_layer = 0
	wall_area.collision_mask  = 2   # Players layer

	var vis := ColorRect.new()
	vis.color    = Color(COL_ULTIMATE.r, COL_ULTIMATE.g, COL_ULTIMATE.b, 0.45)
	vis.size     = Vector2(ULT_WALL_WIDTH, ULT_WALL_HEIGHT)
	vis.position = Vector2(-ULT_WALL_WIDTH * 0.5, -ULT_WALL_HEIGHT * 0.5)
	wall_area.add_child(vis)
	wall_area.global_position = pos

	get_tree().current_scene.add_child(wall_area)

	var elapsed:   float = 0.0
	var tick_cd:   float = 0.5
	while elapsed < ULT_WALL_DURATION:
		await get_tree().physics_frame
		var dt: float = get_physics_process_delta_time()
		elapsed += dt
		tick_cd -= dt
		if tick_cd > 0.0:
			continue
		tick_cd = 0.5
		for body in wall_area.get_overlapping_bodies():
			if body is PlayerController:
				var pc := body as PlayerController
				if pc.peer_id == _get_owner_id():
					continue
				var hs: HealthSystem = pc.get_node_or_null("HealthSystem")
				if hs:
					hs.take_damage(ULT_BURN_DPS * 0.5, _get_owner_id(), WEAPON_ID,
						pc.global_position, false)
				var sem: StatusEffectManager = pc.get_node_or_null("StatusEffectManager")
				if sem:
					sem.apply(StatusEffect.new(StatusEffect.Type.BURN,
						2.0, ULT_BURN_DPS, _get_owner_id()))

	wall_area.queue_free()
	_is_firing_ultimate = false
