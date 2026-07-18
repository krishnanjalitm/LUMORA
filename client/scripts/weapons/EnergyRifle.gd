## EnergyRifle — Fast, precise hitscan-style rifle
##
## Element: Lightning
## Fantasy: A crystalline rifle channelling raw Aether energy.
##
## PRIMARY:   Rapid single shot — fast projectile, low damage, low spread
## SECONDARY: Charged burst — hold to charge, release fires 3-round burst
##             with slight spread; deals 2× single-shot damage per pellet
## ULTIMATE:  OVERCHARGE — fires a massive beam that pierces all enemies,
##             dealing heavy damage and applying Shock for 1.5s

class_name EnergyRifle
extends WeaponBase

# ── Balance ────────────────────────────────────────────────────────────────────

const WEAPON_ID:          int   = 0   # LumoraConstants.WeaponID.ENERGY_RIFLE
const ELEMENT_ID:         int   = 4   # Element.LIGHTNING

const PRI_DAMAGE:         float = 14.0
const PRI_SPEED:          float = 900.0
const PRI_LIFETIME:       float = 1.8

const SEC_CHARGE_TIME:    float = 0.9
const SEC_DAMAGE:         float = 28.0   # Per pellet (×3)
const SEC_SPEED:          float = 780.0
const SEC_SPREAD_RAD:     float = 0.12   # Radians spread per pellet

const ULT_DAMAGE:         float = 70.0
const ULT_PIERCE:         int   = 8      # Hits up to 8 targets
const ULT_SHOCK_DURATION: float = 1.5
const ULT_BEAM_SPEED:     float = 1400.0

# ── Colors / VFX ──────────────────────────────────────────────────────────────

const COL_PRIMARY:   Color = Color(0.6, 0.95, 1.0)
const COL_SECONDARY: Color = Color(0.4, 0.7,  1.0)
const COL_ULTIMATE:  Color = Color(1.0, 1.0,  0.3)

# ── State ──────────────────────────────────────────────────────────────────────

var _charge_timer:    float = 0.0
var _is_charging:     bool  = false

# ── Setup ──────────────────────────────────────────────────────────────────────

func _on_weapon_ready() -> void:
	weapon_name        = "Energy Rifle"
	primary_cooldown   = 0.14
	secondary_cooldown = 1.6
	reload_time        = 0.0
	max_ammo           = -1   # Unlimited

	vfx_muzzle.modulate = COL_PRIMARY


# ── Overrides ─────────────────────────────────────────────────────────────────

func get_weapon_id() -> int: return WEAPON_ID
func get_weapon_name() -> String: return "Energy Rifle"
func get_element() -> int: return ELEMENT_ID


func _fire_primary() -> void:
	var dir: Vector2 = _aim_direction()
	_spawn_projectile({
		"damage":         PRI_DAMAGE,
		"speed":          PRI_SPEED,
		"direction":      dir,
		"lifetime":       PRI_LIFETIME,
		"pierce_count":   0,
		"gravity_scale":  0.0,
		"vfx_color":      COL_PRIMARY,
		"sfx_hit":        "sfx_rifle_hit",
		"can_crit":       true,
		"attack_type":    AttackType.PRIMARY,
	})
	EventBus.sfx_play_requested.emit("sfx_rifle_fire", _muzzle_pos())


func _fire_secondary() -> void:
	## Three-round burst with spread
	var dir: Vector2 = _aim_direction()
	for i in range(3):
		var spread_angle: float = (i - 1) * SEC_SPREAD_RAD
		var burst_dir: Vector2  = dir.rotated(spread_angle)
		_spawn_projectile({
			"damage":        SEC_DAMAGE,
			"speed":         SEC_SPEED,
			"direction":     burst_dir,
			"lifetime":      PRI_LIFETIME,
			"pierce_count":  0,
			"gravity_scale": 0.0,
			"vfx_color":     COL_SECONDARY,
			"sfx_hit":       "sfx_rifle_hit",
			"can_crit":      true,
			"attack_type":   AttackType.SECONDARY,
		})
	EventBus.sfx_play_requested.emit("sfx_rifle_burst", _muzzle_pos())


func _fire_ultimate() -> void:
	## Overcharge beam — single large piercing projectile
	var dir: Vector2 = _aim_direction()
	_spawn_projectile({
		"damage":           ULT_DAMAGE,
		"speed":            ULT_BEAM_SPEED,
		"direction":        dir,
		"lifetime":         1.0,
		"pierce_count":     ULT_PIERCE,
		"gravity_scale":    0.0,
		"explosion_radius": 0.0,
		"status_type":      StatusEffect.Type.SHOCK,
		"status_duration":  ULT_SHOCK_DURATION,
		"status_magnitude": 0.0,
		"vfx_color":        COL_ULTIMATE,
		"sfx_hit":          "sfx_rifle_beam_hit",
		"can_crit":         false,
		"attack_type":      AttackType.ULTIMATE,
	})
	EventBus.sfx_play_requested.emit("sfx_rifle_ultimate", _muzzle_pos())
	_is_firing_ultimate = false
