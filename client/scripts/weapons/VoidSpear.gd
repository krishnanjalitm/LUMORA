## VoidSpear — Powerful, slow high-damage shadow spear
##
## Element: Shadow
## Fantasy: A shard of the Great Fracture itself, crystallised void energy.
##
## PRIMARY:   Void Lance — slow heavy projectile that pierces one enemy
##             and applies Void Mark (amplified next hit ×1.4)
## SECONDARY: PHASE THROW — throw the spear as a bouncing projectile
##             that ricochets off walls up to 3 times, tracking damage
## ULTIMATE:  ECLIPSE WRATH — the player phases into shadow form for 2.5s.
##             In shadow form: fully invisible, rapid void projectiles deal
##             2× damage, all hits void-mark enemies

class_name VoidSpear
extends WeaponBase

# ── Balance ────────────────────────────────────────────────────────────────────

const WEAPON_ID:          int   = 7   # WeaponID.VOID_SPEAR
const ELEMENT_ID:         int   = 7   # Element.SHADOW

const PRI_DAMAGE:         float = 40.0
const PRI_SPEED:          float = 500.0
const PRI_LIFETIME:       float = 2.5
const PRI_VOID_DURATION:  float = 3.5

const SEC_DAMAGE:         float = 25.0   # Per ricochet hit
const SEC_SPEED:          float = 620.0
const SEC_BOUNCE_COUNT:   int   = 3
const SEC_LIFETIME:       float = 3.5

const ULT_DURATION:       float = 2.5
const ULT_FIRE_RATE:      float = 0.2    # Rapid shots every 0.2s
const ULT_DAMAGE:         float = 20.0   # × 2 in shadow form

const COL_PRIMARY:   Color = Color(0.55, 0.1,  0.8)
const COL_SECONDARY: Color = Color(0.4,  0.05, 0.65)
const COL_ULTIMATE:  Color = Color(0.7,  0.2,  1.0)

# ── State ──────────────────────────────────────────────────────────────────────

var _shadow_form:     bool  = false
var _shadow_timer:    float = 0.0
var _ult_fire_cd:     float = 0.0

# ── Setup ──────────────────────────────────────────────────────────────────────

func _on_weapon_ready() -> void:
	weapon_name        = "Void Spear"
	primary_cooldown   = 0.85
	secondary_cooldown = 3.5
	max_ammo           = -1


func _on_weapon_process(delta: float) -> void:
	if not _shadow_form:
		return
	_shadow_timer -= delta
	_ult_fire_cd  -= delta

	if _ult_fire_cd <= 0.0:
		_ult_fire_cd = ULT_FIRE_RATE
		_ult_fire_void_shot()

	if _shadow_timer <= 0.0:
		_end_shadow_form()


func get_weapon_id() -> int: return WEAPON_ID
func get_weapon_name() -> String: return "Void Spear"
func get_element() -> int: return ELEMENT_ID


# ── Attacks ────────────────────────────────────────────────────────────────────

func _fire_primary() -> void:
	var dir: Vector2 = _aim_direction()
	_spawn_projectile({
		"damage":           PRI_DAMAGE,
		"speed":            PRI_SPEED,
		"direction":        dir,
		"lifetime":         PRI_LIFETIME,
		"pierce_count":     1,   # Pierces one enemy
		"gravity_scale":    0.0,
		"status_type":      StatusEffect.Type.VOID_MARK,
		"status_duration":  PRI_VOID_DURATION,
		"status_magnitude": 1.4,
		"vfx_color":        COL_PRIMARY,
		"sfx_hit":          "sfx_void_lance_hit",
		"can_crit":         true,
		"attack_type":      AttackType.PRIMARY,
	})
	EventBus.sfx_play_requested.emit("sfx_void_lance_fire", _muzzle_pos())


func _fire_secondary() -> void:
	## Phase Throw — bouncing spear (handled by Projectile bounce logic via gravity + meta)
	var dir: Vector2 = _aim_direction()
	_spawn_projectile({
		"damage":           SEC_DAMAGE,
		"speed":            SEC_SPEED,
		"direction":        dir,
		"lifetime":         SEC_LIFETIME,
		"pierce_count":     0,
		"gravity_scale":    0.5,
		"bounce_remaining": SEC_BOUNCE_COUNT,   # Custom field Projectile checks
		"vfx_color":        COL_SECONDARY,
		"sfx_hit":          "sfx_void_bounce_hit",
		"can_crit":         false,
		"attack_type":      AttackType.SECONDARY,
	})
	EventBus.sfx_play_requested.emit("sfx_void_throw", _muzzle_pos())


func _fire_ultimate() -> void:
	_begin_shadow_form()
	EventBus.sfx_play_requested.emit("sfx_void_eclipse", _muzzle_pos())


# ── Shadow Form ────────────────────────────────────────────────────────────────

func _begin_shadow_form() -> void:
	_shadow_form  = true
	_shadow_timer = ULT_DURATION
	_ult_fire_cd  = 0.0

	## Make the player visually dark/transparent
	if _owner_controller:
		var visuals: Node2D = _owner_controller.get_node_or_null("Visuals")
		if visuals:
			visuals.modulate = Color(0.3, 0.1, 0.5, 0.55)

	EventBus.ability_activated.emit(_get_owner_id(), "shadow_form")


func _end_shadow_form() -> void:
	_shadow_form        = false
	_is_firing_ultimate = false

	if _owner_controller:
		var visuals: Node2D = _owner_controller.get_node_or_null("Visuals")
		if visuals:
			visuals.modulate = Color.WHITE

	EventBus.sfx_play_requested.emit("sfx_void_eclipse_end", _muzzle_pos())


func _ult_fire_void_shot() -> void:
	var dir: Vector2 = _aim_direction()
	_spawn_projectile({
		"damage":           ULT_DAMAGE * 2.0,   # 2× in shadow form
		"speed":            800.0,
		"direction":        dir,
		"lifetime":         1.5,
		"pierce_count":     0,
		"gravity_scale":    0.0,
		"status_type":      StatusEffect.Type.VOID_MARK,
		"status_duration":  3.0,
		"status_magnitude": 1.4,
		"vfx_color":        COL_ULTIMATE,
		"sfx_hit":          "sfx_void_lance_hit",
		"can_crit":         true,
		"attack_type":      AttackType.ULTIMATE,
	})
