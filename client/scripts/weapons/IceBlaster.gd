## IceBlaster — Area denial & freeze weapon
##
## Element: Ice
## Fantasy: A cryo-pack nozzle channelling sub-zero Aether crystals.
##
## PRIMARY:   Ice Shard — rapid frost projectile that slows on hit
##             and leaves a 0.6s ice patch on impact with terrain
## SECONDARY: ICE WALL — creates a static ice block at cursor
##             that blocks movement (world collision) for 3s
## ULTIMATE:  BLIZZARD — 5s sustained ice storm around the player.
##             Constant stream of shards in all directions, freezing
##             any enemy that stays inside for >1.5s

class_name IceBlaster
extends WeaponBase

# ── Balance ────────────────────────────────────────────────────────────────────

const WEAPON_ID:          int   = 5   # WeaponID.ICE_BLASTER
const ELEMENT_ID:         int   = 5   # Element.ICE

const PRI_DAMAGE:         float = 12.0
const PRI_SPEED:          float = 650.0
const PRI_LIFETIME:       float = 1.6
const PRI_SLOW_DURATION:  float = 1.8
const PRI_SLOW_FACTOR:    float = 0.5

const SEC_WALL_DURATION:  float = 3.0
const SEC_WALL_DIST:      float = 80.0

const ULT_DURATION:       float = 5.0
const ULT_FIRE_RATE:      float = 0.12   # Shards per second
const ULT_SHARD_DAMAGE:   float = 6.0
const ULT_FREEZE_THRESH:  float = 1.5    # Seconds inside storm to freeze

const COL_PRIMARY:    Color = Color(0.6, 0.95, 1.0)
const COL_SECONDARY:  Color = Color(0.7, 0.98, 1.0)
const COL_ULTIMATE:   Color = Color(0.85, 1.0,  1.0)

# ── State ──────────────────────────────────────────────────────────────────────

var _ult_active:    bool  = false
var _ult_timer:     float = 0.0
var _ult_fire_cd:   float = 0.0
var _in_storm_time: Dictionary = {}   # peer_id → accumulated time

# ── Setup ──────────────────────────────────────────────────────────────────────

func _on_weapon_ready() -> void:
	weapon_name        = "Ice Blaster"
	primary_cooldown   = 0.18
	secondary_cooldown = 5.0
	max_ammo           = -1


func get_weapon_id() -> int: return WEAPON_ID
func get_weapon_name() -> String: return "Ice Blaster"
func get_element() -> int: return ELEMENT_ID


func _on_weapon_process(delta: float) -> void:
	if not _ult_active:
		return
	_ult_timer   -= delta
	_ult_fire_cd -= delta
	if _ult_timer <= 0.0:
		_ult_active = false
		_is_firing_ultimate = false
		return
	if _ult_fire_cd <= 0.0:
		_ult_fire_cd = ULT_FIRE_RATE
		_ult_fire_shard()
	_ult_check_freeze_threshold(delta)


# ── Attacks ────────────────────────────────────────────────────────────────────

func _fire_primary() -> void:
	var dir: Vector2 = _aim_direction()
	_spawn_projectile({
		"damage":           PRI_DAMAGE,
		"speed":            PRI_SPEED,
		"direction":        dir,
		"lifetime":         PRI_LIFETIME,
		"pierce_count":     0,
		"gravity_scale":    0.0,
		"status_type":      StatusEffect.Type.SLOW,
		"status_duration":  PRI_SLOW_DURATION,
		"status_magnitude": PRI_SLOW_FACTOR,
		"vfx_color":        COL_PRIMARY,
		"sfx_hit":          "sfx_ice_hit",
		"can_crit":         true,
		"attack_type":      AttackType.PRIMARY,
	})
	EventBus.sfx_play_requested.emit("sfx_ice_fire", _muzzle_pos())


func _fire_secondary() -> void:
	## Ice Wall — static blocking entity placed in front of caster
	if _owner_controller == null:
		return
	var wall_pos: Vector2 = _owner_controller.global_position + \
		Vector2(float(_facing()) * SEC_WALL_DIST, -20.0)
	_spawn_ice_wall(wall_pos, SEC_WALL_DURATION)
	EventBus.sfx_play_requested.emit("sfx_ice_wall", _muzzle_pos())


func _fire_ultimate() -> void:
	_ult_active  = true
	_ult_timer   = ULT_DURATION
	_ult_fire_cd = 0.0
	_in_storm_time.clear()
	EventBus.sfx_play_requested.emit("sfx_ice_blizzard_start", _muzzle_pos())


# ── Helpers ────────────────────────────────────────────────────────────────────

func _ult_fire_shard() -> void:
	for angle_deg in [0, 45, 90, 135, 180, 225, 270, 315]:
		var dir: Vector2 = Vector2.RIGHT.rotated(deg_to_rad(float(angle_deg)))
		_spawn_projectile({
			"damage":        ULT_SHARD_DAMAGE,
			"speed":         PRI_SPEED,
			"direction":     dir,
			"lifetime":      0.7,
			"pierce_count":  0,
			"gravity_scale": 0.0,
			"vfx_color":     COL_ULTIMATE,
			"sfx_hit":       "sfx_ice_hit",
			"can_crit":      false,
			"attack_type":   AttackType.ULTIMATE,
		})


func _ult_check_freeze_threshold(delta: float) -> void:
	if _owner_controller == null:
		return
	var storm_radius: float = 120.0
	for player in get_tree().get_nodes_in_group("player"):
		if not (player is PlayerController):
			continue
		var pc := player as PlayerController
		if pc.peer_id == _get_owner_id():
			continue
		var dist: float = pc.global_position.distance_to(_owner_controller.global_position)
		if dist <= storm_radius:
			_in_storm_time[pc.peer_id] = _in_storm_time.get(pc.peer_id, 0.0) + delta
			if _in_storm_time[pc.peer_id] >= ULT_FREEZE_THRESH:
				var sem: StatusEffectManager = pc.get_node_or_null("StatusEffectManager")
				if sem and not sem.has_effect(StatusEffect.Type.FREEZE):
					sem.apply(StatusEffect.new(StatusEffect.Type.FREEZE, 1.5, 0.0, _get_owner_id()))
				_in_storm_time[pc.peer_id] = 0.0
		else:
			_in_storm_time.erase(pc.peer_id)


func _spawn_ice_wall(pos: Vector2, duration: float) -> void:
	## Procedurally create a temporary StaticBody2D ice wall node
	var wall := StaticBody2D.new()
	wall.collision_layer = 1
	var shape := CollisionShape2D.new()
	var rect  := RectangleShape2D.new()
	rect.size = Vector2(20.0, 80.0)
	shape.shape = rect
	wall.add_child(shape)

	var vis := ColorRect.new()
	vis.color = COL_SECONDARY
	vis.size  = Vector2(20.0, 80.0)
	vis.position = Vector2(-10.0, -40.0)
	wall.add_child(vis)

	wall.global_position = pos
	get_tree().current_scene.add_child(wall)

	await get_tree().create_timer(duration).timeout
	wall.queue_free()
