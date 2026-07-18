## PlayerReplica — Remote Player Visual Representation with Snapshot Interpolation
##
## One PlayerReplica exists per remote peer.
## It receives WorldSnapshot updates and interpolates the visual position
## between the two most recent states using a delay buffer.
##
## Interpolation model:
##   Render time = server_time - interpolation_delay
##   Where interpolation_delay ≈ (RTT/2 + 1 buffer tick)
##
## The replica does NOT run physics — it only moves its visual position.
## Projectiles fired by remote players are shown by a mirrored Projectile
## spawned by NetworkedSpawner.

class_name PlayerReplica
extends Node2D

# ── Constants ──────────────────────────────────────────────────────────────────

## How many ticks of buffer we keep for smooth interpolation
const INTERP_BUFFER: int = 4

# ── Exports ────────────────────────────────────────────────────────────────────

@export var peer_id: int = -1   ## Peer this replica represents

# ── Node References ────────────────────────────────────────────────────────────

@onready var sprite:        Node2D          = $Visuals
@onready var health_bar:    ProgressBar     = $HealthBar
@onready var name_label:    Label           = $NameLabel
@onready var anim_player:   AnimationPlayer = $AnimationPlayer
@onready var status_icons:  HBoxContainer   = $StatusIcons

# ── State ──────────────────────────────────────────────────────────────────────

## Circular buffer of received snapshots ordered by tick
var _snap_buffer:   Array[SnapshotBuffer.PlayerSnapshot] = []
var _render_tick:   float = 0.0   ## Fractional render time in ticks
var _display_name:  String = "Player"
var _max_hp:        float = 100.0

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	_snap_buffer.resize(INTERP_BUFFER + 2)

	# Wire EventBus signals
	EventBus.health_changed.connect(_on_health_changed)
	EventBus.status_effect_applied.connect(_on_status_applied)
	EventBus.status_effect_removed.connect(_on_status_removed)
	EventBus.player_killed.connect(_on_player_killed)


func _process(delta: float) -> void:
	_render_tick += delta / NetworkClock.TICK_DELTA
	_interpolate()


# ── Public API ─────────────────────────────────────────────────────────────────

## Initialise with display name and max HP.
func setup(display_name: String, max_hp: float = 100.0) -> void:
	_display_name = display_name
	_max_hp       = max_hp
	name_label.text = display_name
	health_bar.max_value = max_hp
	health_bar.value     = max_hp


## Push a new snapshot from the server (called by NetworkSyncManager).
func push_snapshot(snap: SnapshotBuffer.PlayerSnapshot) -> void:
	# Insert maintaining tick order in ring buffer
	for i in range(_snap_buffer.size() - 1, -1, -1):
		if _snap_buffer[i] == null or _snap_buffer[i].tick < snap.tick:
			_snap_buffer.insert(i + 1, snap)
			if _snap_buffer.size() > INTERP_BUFFER + 2:
				_snap_buffer.pop_front()
			return
	_snap_buffer.push_front(snap)


## Force an immediate teleport (on respawn, room join).
func teleport_to(pos: Vector2) -> void:
	global_position = pos
	_snap_buffer.clear()
	_snap_buffer.resize(INTERP_BUFFER + 2)


# ── Interpolation ─────────────────────────────────────────────────────────────

func _interpolate() -> void:
	var delay: int = NetworkClock.interpolation_buffer_ticks()
	var render: float = float(NetworkClock.server_tick) - float(delay)

	# Find the two snapshots straddling render time
	var from_snap: SnapshotBuffer.PlayerSnapshot = null
	var to_snap:   SnapshotBuffer.PlayerSnapshot = null

	for i in range(_snap_buffer.size() - 1, -1, -1):
		var s = _snap_buffer[i]
		if s == null:
			continue
		if float(s.tick) <= render and from_snap == null:
			from_snap = s
		elif float(s.tick) > render and to_snap == null:
			to_snap = s
		if from_snap != null and to_snap != null:
			break

	if from_snap == null:
		return

	if to_snap == null:
		# Extrapolate using last known velocity
		var age: float = (render - float(from_snap.tick)) * NetworkClock.TICK_DELTA
		age = clampf(age, 0.0, 0.25)   # Cap extrapolation at 250ms
		global_position = from_snap.pos + from_snap.vel * age
		_update_visuals(from_snap)
		return

	# Interpolate between from and to
	var t: float = (render - float(from_snap.tick)) / float(to_snap.tick - from_snap.tick)
	t = clampf(t, 0.0, 1.0)
	global_position = from_snap.pos.lerp(to_snap.pos, t)
	_update_visuals(from_snap if t < 0.5 else to_snap)


func _update_visuals(snap: SnapshotBuffer.PlayerSnapshot) -> void:
	sprite.scale.x = float(snap.facing)
	_update_animation(snap)


func _update_animation(snap: SnapshotBuffer.PlayerSnapshot) -> void:
	if snap.dashing:
		if anim_player.has_animation("dash"): anim_player.play("dash")
	elif snap.wall_slide:
		if anim_player.has_animation("wall_slide"): anim_player.play("wall_slide")
	elif not snap.grounded:
		if snap.vel.y < 0:
			if anim_player.has_animation("jump"): anim_player.play("jump")
		else:
			if anim_player.has_animation("fall"): anim_player.play("fall")
	elif snap.vel.length() > 20.0:
		if anim_player.has_animation("run"): anim_player.play("run")
	else:
		if anim_player.has_animation("idle"): anim_player.play("idle")


# ── EventBus Callbacks ────────────────────────────────────────────────────────

func _on_health_changed(player_id: int, current: float, _max: float) -> void:
	if player_id != peer_id:
		return
	health_bar.value = current


func _on_status_applied(target_id: int, effect_type: int, _duration: float) -> void:
	if target_id != peer_id:
		return
	var badge := ColorRect.new()
	badge.name = "se_%d" % effect_type
	badge.custom_minimum_size = Vector2(14, 14)
	badge.color = StatusEffect.TYPE_COLORS.get(effect_type, Color.GRAY)
	status_icons.add_child(badge)


func _on_status_removed(target_id: int, effect_type: int) -> void:
	if target_id != peer_id:
		return
	var badge: Node = status_icons.get_node_or_null("se_%d" % effect_type)
	if badge:
		badge.queue_free()


func _on_player_killed(victim_id: int, _killer_id: int, _weapon_id: int) -> void:
	if victim_id != peer_id:
		return
	visible = false
	health_bar.value = 0.0
