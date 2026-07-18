## PhotonBlade — Melee energy sword with dash-attack
##
## Element: Light
## Fantasy: A blade of pure condensed Lumina crystal energy.
##
## PRIMARY:   Slash combo — 3-hit melee sequence via overlap Area2D
##             Hit 1: 20dmg | Hit 2: 20dmg | Hit 3: 30dmg + knockback
## SECONDARY: BLINK STRIKE — teleport to nearest enemy within 180px
##             and deal 45 damage + brief blind
## ULTIMATE:  RADIANT JUDGMENT — 360° spinning slash in 150px radius,
##             massive damage + applies Blinded to all hit enemies (1.5s)

class_name PhotonBlade
extends WeaponBase

# ── Balance ────────────────────────────────────────────────────────────────────

const WEAPON_ID:            int   = 2   # WeaponID.PHOTON_BLADE
const ELEMENT_ID:           int   = 8   # Element.LIGHT

## Combo
const COMBO_DAMAGE:         Array = [20.0, 20.0, 30.0]
const COMBO_RANGE:          float = 75.0   # Melee arc half-width in px
const COMBO_HEIGHT:         float = 60.0
const COMBO_KNOCKBACK_3:    Vector2 = Vector2(250.0, -120.0)
const COMBO_WINDOW:         float = 0.6    # Time to press next hit before reset

## Secondary
const SEC_BLINK_RANGE:      float = 200.0
const SEC_DAMAGE:           float = 45.0
const SEC_BLIND_DURATION:   float = 0.8

## Ultimate
const ULT_RADIUS:           float = 150.0
const ULT_DAMAGE:           float = 55.0
const ULT_BLIND_DURATION:   float = 1.5

const COL_PRIMARY:          Color = Color(1.0, 0.98, 0.88)
const COL_SECONDARY:        Color = Color(1.0, 0.95, 0.6)
const COL_ULTIMATE:         Color = Color(1.0, 1.0,  1.0)

# ── State ──────────────────────────────────────────────────────────────────────

var _combo_index:    int   = 0
var _combo_timer:    float = 0.0
var _combo_active:   bool  = false

# ── Node References ────────────────────────────────────────────────────────────

@onready var slash_area: Area2D = $SlashArea
@onready var slash_col:  CollisionShape2D = $SlashArea/SlashShape
@onready var slash_vfx:  GPUParticles2D = $SlashVFX

# ── Setup ──────────────────────────────────────────────────────────────────────

func _on_weapon_ready() -> void:
	weapon_name        = "Photon Blade"
	primary_cooldown   = 0.38   # Per swing
	secondary_cooldown = 2.2
	max_ammo           = -1
	slash_area.body_entered.connect(_on_slash_body)
	slash_col.disabled = true


func _on_weapon_process(delta: float) -> void:
	if _combo_active:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo_index  = 0
			_combo_active = false


# ── Overrides ─────────────────────────────────────────────────────────────────

func get_weapon_id() -> int: return WEAPON_ID
func get_weapon_name() -> String: return "Photon Blade"
func get_element() -> int: return ELEMENT_ID


func _fire_primary() -> void:
	var dmg: float = COMBO_DAMAGE[_combo_index]
	_activate_slash_area(dmg, _combo_index == 2)
	anim_player.play("slash_%d" % (_combo_index + 1))
	EventBus.sfx_play_requested.emit("sfx_blade_slash_%d" % (_combo_index + 1), _muzzle_pos())

	_combo_index = (_combo_index + 1) % 3
	_combo_timer  = COMBO_WINDOW
	_combo_active = true


func _fire_secondary() -> void:
	## Blink Strike — find nearest enemy and teleport to it
	var nearest: PlayerController = _find_nearest_enemy(SEC_BLINK_RANGE)
	if nearest == null:
		return

	if _owner_controller:
		_owner_controller.global_position = nearest.global_position + Vector2(0, -30)

	var hs: HealthSystem = nearest.get_node_or_null("HealthSystem")
	if hs:
		hs.take_damage(SEC_DAMAGE, _get_owner_id(), WEAPON_ID,
			nearest.global_position, false)

	var sem: StatusEffectManager = nearest.get_node_or_null("StatusEffectManager")
	if sem:
		sem.apply(StatusEffect.new(StatusEffect.Type.BLINDED, SEC_BLIND_DURATION, 0.0, _get_owner_id()))

	EventBus.sfx_play_requested.emit("sfx_blade_blink", _muzzle_pos())
	EventBus.melee_hit.emit(_get_owner_id(), nearest.peer_id, SEC_DAMAGE, nearest.global_position)


func _fire_ultimate() -> void:
	## Radiant Judgment — 360° AoE
	if _owner_controller == null:
		return
	var center: Vector2 = _owner_controller.global_position

	for player in get_tree().get_nodes_in_group("player"):
		if player is PlayerController:
			var pc := player as PlayerController
			if pc.peer_id == _get_owner_id():
				continue
			var dist: float = pc.global_position.distance_to(center)
			if dist > ULT_RADIUS:
				continue
			var hs: HealthSystem = pc.get_node_or_null("HealthSystem")
			if hs:
				hs.take_damage(ULT_DAMAGE, _get_owner_id(), WEAPON_ID,
					pc.global_position, false)
			var sem: StatusEffectManager = pc.get_node_or_null("StatusEffectManager")
			if sem:
				sem.apply(StatusEffect.new(StatusEffect.Type.BLINDED,
					ULT_BLIND_DURATION, 0.0, _get_owner_id()))
			EventBus.melee_hit.emit(_get_owner_id(), pc.peer_id, ULT_DAMAGE, pc.global_position)

	EventBus.sfx_play_requested.emit("sfx_blade_ultimate", _muzzle_pos())
	slash_vfx.restart()
	_is_firing_ultimate = false


# ── Slash Area ─────────────────────────────────────────────────────────────────

func _activate_slash_area(damage: float, do_knockback: bool) -> void:
	slash_col.disabled = false
	# Position the arc in front of the player
	var facing: int = _facing()
	slash_area.position = Vector2(COMBO_RANGE * 0.5 * float(facing), 0.0)

	await get_tree().create_timer(0.12).timeout
	slash_col.disabled = true

	# Immediately capture and process hits
	for body in slash_area.get_overlapping_bodies():
		if body is PlayerController:
			var pc := body as PlayerController
			if pc.peer_id == _get_owner_id():
				continue
			var hs: HealthSystem = pc.get_node_or_null("HealthSystem")
			if hs:
				hs.take_damage(damage, _get_owner_id(), WEAPON_ID,
					pc.global_position, false)
			if do_knockback:
				pc.velocity += Vector2(COMBO_KNOCKBACK_3.x * float(facing), COMBO_KNOCKBACK_3.y)
			EventBus.melee_hit.emit(_get_owner_id(), pc.peer_id, damage, pc.global_position)

	slash_vfx.modulate = COL_PRIMARY
	slash_vfx.restart()


func _on_slash_body(_body: Node) -> void:
	pass   # Handled in _activate_slash_area


func _find_nearest_enemy(max_dist: float) -> PlayerController:
	var nearest: PlayerController = null
	var best_dist: float = max_dist
	for player in get_tree().get_nodes_in_group("player"):
		if player is PlayerController:
			var pc := player as PlayerController
			if pc.peer_id == _get_owner_id():
				continue
			var d: float = pc.global_position.distance_to(_owner_controller.global_position)
			if d < best_dist:
				best_dist = d
				nearest   = pc
	return nearest
