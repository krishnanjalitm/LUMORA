## ArcBow — Precise charged bow with arcing projectile
##
## Element: Wind
## Fantasy: A living wood bow that fires arrows of compressed air.
##
## PRIMARY:   Quick arrow — fast arc-trajectory shot, medium damage
## SECONDARY: Fully charged arrow — hold LMB for 0.8s, releases
##             a homing arrow that tracks nearest enemy for 0.6s
## ULTIMATE:  STORM VOLLEY — fires 8 arrows in a wide fan arc,
##             applying Slow to all targets hit for 2.5s

class_name ArcBow
extends WeaponBase

# ── Balance ────────────────────────────────────────────────────────────────────

const WEAPON_ID:       int   = 1   # WeaponID.ARC_BOW
const ELEMENT_ID:      int   = 3   # Element.WIND

const PRI_DAMAGE:      float = 22.0
const PRI_SPEED:       float = 680.0
const PRI_GRAVITY:     float = 0.18   # Slight arc drop
const PRI_LIFETIME:    float = 2.2

const SEC_CHARGE_TIME: float = 0.8
const SEC_DAMAGE:      float = 48.0
const SEC_SPEED:       float = 820.0
const SEC_TRACK_TIME:  float = 0.6   # Homing duration

const ULT_ARROW_COUNT: int   = 8
const ULT_FAN_SPREAD:  float = PI / 2.5    # ~72° total fan
const ULT_DAMAGE:      float = 18.0        # Per arrow
const ULT_SLOW_DURATION: float = 2.5
const ULT_SLOW_FACTOR: float = 0.45        # 45% speed

const COL_PRIMARY:   Color = Color(0.7, 1.0, 0.5)
const COL_SECONDARY: Color = Color(0.5, 1.0, 0.3)
const COL_ULTIMATE:  Color = Color(0.8, 1.0, 0.7)

# ── State ──────────────────────────────────────────────────────────────────────

var _charge_timer:  float = 0.0
var _is_charging:   bool  = false

# ── Setup ──────────────────────────────────────────────────────────────────────

func _on_weapon_ready() -> void:
	weapon_name        = "Arc Bow"
	primary_cooldown   = 0.55
	secondary_cooldown = 1.8
	max_ammo           = -1


# ── Overrides ─────────────────────────────────────────────────────────────────

func get_weapon_id() -> int: return WEAPON_ID
func get_weapon_name() -> String: return "Arc Bow"
func get_element() -> int: return ELEMENT_ID


func _on_weapon_process(delta: float) -> void:
	if _is_charging:
		_charge_timer += delta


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
		"sfx_hit":       "sfx_bow_hit",
		"can_crit":      true,
		"attack_type":   AttackType.PRIMARY,
	})
	EventBus.sfx_play_requested.emit("sfx_bow_fire", _muzzle_pos())


func _fire_secondary() -> void:
	## Homing charged arrow
	var dir: Vector2 = _aim_direction()
	_spawn_projectile({
		"damage":        SEC_DAMAGE,
		"speed":         SEC_SPEED,
		"direction":     dir,
		"lifetime":      2.0,
		"pierce_count":  0,
		"gravity_scale": 0.0,
		"vfx_color":     COL_SECONDARY,
		"sfx_hit":       "sfx_bow_charged_hit",
		"can_crit":      true,
		"track_time":    SEC_TRACK_TIME,   # Projectile reads this for homing logic
		"attack_type":   AttackType.SECONDARY,
	})
	EventBus.sfx_play_requested.emit("sfx_bow_charged", _muzzle_pos())


func _fire_ultimate() -> void:
	## Storm Volley — fan of 8 arrows
	var base_dir:   Vector2 = _aim_direction()
	var step:       float   = ULT_FAN_SPREAD / float(ULT_ARROW_COUNT - 1)
	var start_angle:float   = -ULT_FAN_SPREAD * 0.5

	for i in range(ULT_ARROW_COUNT):
		var angle: float   = start_angle + step * float(i)
		var dir:   Vector2 = base_dir.rotated(angle)
		_spawn_projectile({
			"damage":           ULT_DAMAGE,
			"speed":            PRI_SPEED,
			"direction":        dir,
			"lifetime":         PRI_LIFETIME,
			"pierce_count":     0,
			"gravity_scale":    PRI_GRAVITY,
			"status_type":      StatusEffect.Type.SLOW,
			"status_duration":  ULT_SLOW_DURATION,
			"status_magnitude": ULT_SLOW_FACTOR,
			"vfx_color":        COL_ULTIMATE,
			"sfx_hit":          "sfx_bow_hit",
			"can_crit":         false,
			"attack_type":      AttackType.ULTIMATE,
		})
	EventBus.sfx_play_requested.emit("sfx_bow_ultimate", _muzzle_pos())
	_is_firing_ultimate = false
