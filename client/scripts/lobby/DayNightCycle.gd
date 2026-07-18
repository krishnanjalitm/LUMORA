## DayNightCycle — Ambient Color & Light Transition System
##
## Smoothly shifts sky color, ambient light, and particle tints
## through a full day/night cycle over a configurable real-time duration.
##
## Phases: Dawn → Morning → Noon → Afternoon → Dusk → Night → Midnight
## Each phase defines sky_top, sky_bottom, ambient_color, sun_energy.

class_name DayNightCycle
extends Node

# ── Signals ────────────────────────────────────────────────────────────────────

signal phase_changed(phase_name: String)
signal time_of_day_updated(normalized: float)   ## 0.0 = midnight, 0.5 = noon

# ── Constants ──────────────────────────────────────────────────────────────────

## Full day duration in real seconds.  Default: 8 minutes per cycle.
const DAY_DURATION: float = 480.0

class DayPhase:
	var name:          String
	var time:          float    ## 0.0–1.0 cycle position
	var sky_top:       Color
	var sky_bottom:    Color
	var ambient:       Color
	var sun_energy:    float

	func _init(n, t, st, sb, a, se) -> void:
		name = n; time = t; sky_top = st; sky_bottom = sb; ambient = a; sun_energy = se

const PHASES: Array = [
	# name        time   sky_top                    sky_bottom                ambient                    sun_energy
	["midnight",  0.00,  Color(0.02,0.02,0.08),     Color(0.04,0.02,0.12),   Color(0.08,0.06,0.14),     0.0  ],
	["dawn",      0.18,  Color(0.10,0.06,0.20),     Color(0.55,0.28,0.12),   Color(0.30,0.18,0.22),     0.3  ],
	["morning",   0.28,  Color(0.20,0.35,0.70),     Color(0.80,0.60,0.35),   Color(0.65,0.62,0.60),     0.75 ],
	["noon",      0.50,  Color(0.10,0.28,0.72),     Color(0.45,0.68,0.95),   Color(0.85,0.85,0.80),     1.0  ],
	["afternoon", 0.68,  Color(0.08,0.22,0.60),     Color(0.75,0.52,0.22),   Color(0.72,0.65,0.55),     0.85 ],
	["dusk",      0.80,  Color(0.18,0.08,0.22),     Color(0.85,0.30,0.10),   Color(0.38,0.22,0.28),     0.35 ],
	["night",     0.90,  Color(0.02,0.02,0.10),     Color(0.06,0.04,0.18),   Color(0.10,0.08,0.18),     0.05 ],
]

# ── Node References ────────────────────────────────────────────────────────────

@onready var sky_gradient:  ColorRect     = $SkyGradient
@onready var sky_top_rect:  ColorRect     = $SkyGradient/SkyTop
@onready var sky_bot_rect:  ColorRect     = $SkyGradient/SkyBottom
@onready var ambient_light: PointLight2D  = $AmbientLight
@onready var sun_sprite:    Sprite2D      = $SunMoon
@onready var star_particles:GPUParticles2D = $Stars

# ── State ──────────────────────────────────────────────────────────────────────

var time_of_day:    float  = 0.30   ## Start at morning
var _current_phase: int    = 0
var _paused:        bool   = false

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	_apply_time(time_of_day)


func _process(delta: float) -> void:
	if _paused:
		return
	time_of_day = fmod(time_of_day + delta / DAY_DURATION, 1.0)
	_update_cycle()
	time_of_day_updated.emit(time_of_day)


# ── Public API ─────────────────────────────────────────────────────────────────

func set_time(normalized: float) -> void:
	time_of_day = clampf(normalized, 0.0, 1.0)
	_apply_time(time_of_day)


func pause_cycle(paused: bool) -> void:
	_paused = paused


# ── Private ────────────────────────────────────────────────────────────────────

func _update_cycle() -> void:
	_apply_time(time_of_day)


func _apply_time(t: float) -> void:
	## Find the two bounding phases
	var from_idx: int = 0
	var to_idx:   int = 0
	for i in range(PHASES.size()):
		if float(PHASES[i][1]) <= t:
			from_idx = i
		else:
			to_idx = i
			break
	to_idx = (from_idx + 1) % PHASES.size()

	var from_t: float = float(PHASES[from_idx][1])
	var to_t:   float = float(PHASES[to_idx][1])
	if to_t <= from_t:
		to_t += 1.0   # Wrap midnight
	var phase_t: float = clampf((t - from_t) / (to_t - from_t), 0.0, 1.0)

	var sky_top:  Color = (PHASES[from_idx][2] as Color).lerp(PHASES[to_idx][2] as Color, phase_t)
	var sky_bot:  Color = (PHASES[from_idx][3] as Color).lerp(PHASES[to_idx][3] as Color, phase_t)
	var amb:      Color = (PHASES[from_idx][4] as Color).lerp(PHASES[to_idx][4] as Color, phase_t)
	var sun_e:    float = lerp(float(PHASES[from_idx][5]), float(PHASES[to_idx][5]), phase_t)

	sky_top_rect.color  = sky_top
	sky_bot_rect.color  = sky_bot
	ambient_light.color = amb
	ambient_light.energy = sun_e

	# Stars visible at night
	star_particles.emitting = time_of_day > 0.82 or time_of_day < 0.22
	star_particles.modulate.a = clampf(
		remap(time_of_day, 0.85, 0.95, 0.0, 1.0) if time_of_day > 0.8
		else remap(time_of_day, 0.18, 0.08, 0.0, 1.0),
		0.0, 1.0
	)

	# Phase name change
	var phase_name: String = PHASES[from_idx][0]
	if from_idx != _current_phase:
		_current_phase = from_idx
		phase_changed.emit(phase_name)
