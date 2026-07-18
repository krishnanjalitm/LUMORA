## WeaponHUD — In-game weapon information overlay
##
## Displays:
##   - Current weapon name + element color badge
##   - Ammo / infinite indicator
##   - Primary cooldown ring
##   - Secondary cooldown ring
##   - Ultimate energy bar with "READY" flash
##   - Status effect icons on self
##   - Reload progress bar
##
## Wired via EventBus signals and direct WeaponBase signal bindings.

class_name WeaponHUD
extends CanvasLayer

# ── Node References ────────────────────────────────────────────────────────────

@onready var weapon_name_label:  Label       = $Root/Header/WeaponName
@onready var element_badge:      ColorRect   = $Root/Header/ElementBadge
@onready var ammo_label:         Label       = $Root/AmmoRow/AmmoLabel
@onready var reload_bar:         ProgressBar = $Root/AmmoRow/ReloadBar
@onready var primary_cd_bar:     ProgressBar = $Root/CDRow/PrimaryCD
@onready var secondary_cd_bar:   ProgressBar = $Root/CDRow/SecondaryCD
@onready var ult_bar:            ProgressBar = $Root/UltRow/UltBar
@onready var ult_ready_label:    Label       = $Root/UltRow/UltReadyLabel
@onready var status_container:   HBoxContainer = $Root/StatusRow

# ── Constants ──────────────────────────────────────────────────────────────────

const ELEMENT_COLORS: Dictionary = {
	0: Color(0.8, 0.8, 0.8),
	1: Color(1.0, 0.35, 0.1),   # FIRE
	2: Color(0.15, 0.6, 1.0),   # WATER
	3: Color(0.7, 1.0, 0.7),    # WIND
	4: Color(1.0, 0.95, 0.1),   # LIGHTNING
	5: Color(0.6, 0.95, 1.0),   # ICE
	6: Color(0.3, 0.85, 0.3),   # NATURE
	7: Color(0.5, 0.2, 0.7),    # SHADOW
	8: Color(1.0, 0.98, 0.88),  # LIGHT
}

# ── State ──────────────────────────────────────────────────────────────────────

var _current_weapon: WeaponBase = null
var _ult_flash_timer: float = 0.0

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	ult_ready_label.visible = false
	EventBus.weapon_switched.connect(_on_weapon_switched)
	EventBus.ultimate_energy_changed.connect(_on_ult_energy)
	EventBus.status_effect_applied.connect(_on_status_applied)
	EventBus.status_effect_removed.connect(_on_status_removed)
	EventBus.weapon_ultimate_activated.connect(_on_ultimate_activated)
	reload_bar.value  = 100.0
	reload_bar.visible = false


func _process(delta: float) -> void:
	if _ult_flash_timer > 0.0:
		_ult_flash_timer -= delta
		ult_ready_label.visible = fmod(_ult_flash_timer, 0.4) > 0.2
	else:
		ult_ready_label.visible = _current_weapon != null and _current_weapon.is_ultimate_ready()


# ── Public API ─────────────────────────────────────────────────────────────────

## Bind to a specific weapon. Called by WeaponSlot on equip.
func bind_weapon(weapon: WeaponBase) -> void:
	# Disconnect previous
	if _current_weapon != null:
		if _current_weapon.cooldown_changed.is_connected(_on_cooldown):
			_current_weapon.cooldown_changed.disconnect(_on_cooldown)
		if _current_weapon.ammo_changed.is_connected(_on_ammo):
			_current_weapon.ammo_changed.disconnect(_on_ammo)
		if _current_weapon.reload_started.is_connected(_on_reload_started):
			_current_weapon.reload_started.disconnect(_on_reload_started)
		if _current_weapon.reload_finished.is_connected(_on_reload_finished):
			_current_weapon.reload_finished.disconnect(_on_reload_finished)

	_current_weapon = weapon
	if weapon == null:
		return

	weapon.cooldown_changed.connect(_on_cooldown)
	weapon.ammo_changed.connect(_on_ammo)
	weapon.reload_started.connect(_on_reload_started)
	weapon.reload_finished.connect(_on_reload_finished)

	weapon_name_label.text  = weapon.get_weapon_name()
	element_badge.color     = ELEMENT_COLORS.get(weapon.get_element(), Color.WHITE)
	_update_ammo_display(weapon)
	ult_bar.value           = weapon.get_ultimate_energy() * 100.0


# ── Signal Handlers ────────────────────────────────────────────────────────────

func _on_cooldown(primary_ratio: float, secondary_ratio: float) -> void:
	primary_cd_bar.value   = primary_ratio   * 100.0
	secondary_cd_bar.value = secondary_ratio * 100.0


func _on_ammo(current: int, _maximum: int) -> void:
	if current < 0:
		ammo_label.text = "∞"
	else:
		ammo_label.text = str(current)


func _on_reload_started(duration: float) -> void:
	reload_bar.visible = true
	reload_bar.value   = 0.0
	var tween := create_tween()
	tween.tween_property(reload_bar, "value", 100.0, duration)


func _on_reload_finished() -> void:
	reload_bar.visible = false


func _on_weapon_switched(_player_id: int, weapon_id: int) -> void:
	# WeaponSlot calls bind_weapon() directly; this just updates the badge
	pass


func _on_ult_energy(_player_id: int, _weapon_id: int, ratio: float) -> void:
	ult_bar.value = ratio * 100.0
	if ratio >= 1.0:
		_ult_flash_timer = 2.0


func _on_ultimate_activated(_player_id: int, _weapon_id: int) -> void:
	ult_bar.value           = 0.0
	ult_ready_label.visible = false
	_ult_flash_timer        = 0.0


func _on_status_applied(_target_id: int, effect_type: int, _duration: float) -> void:
	# Create a small icon in status_container
	var badge := ColorRect.new()
	badge.name              = "Status_%d" % effect_type
	badge.custom_minimum_size = Vector2(18, 18)
	badge.color             = StatusEffect.TYPE_COLORS.get(effect_type, Color.GRAY)
	status_container.add_child(badge)


func _on_status_removed(_target_id: int, effect_type: int) -> void:
	var badge: Node = status_container.get_node_or_null("Status_%d" % effect_type)
	if badge:
		badge.queue_free()


# ── Private ────────────────────────────────────────────────────────────────────

func _update_ammo_display(weapon: WeaponBase) -> void:
	if weapon.max_ammo <= 0:
		ammo_label.text = "∞"
	else:
		ammo_label.text = str(weapon.max_ammo)
