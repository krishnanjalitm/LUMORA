## NetworkClock — Authoritative Server-Synchronized Tick Clock
##
## Autoload singleton.  Maintains a monotonic server-aligned tick counter
## used by every networked system (input history, snapshot buffer, lag comp).
##
## Design
## ───────
## • Server emits its tick number in every state broadcast.
## • Client adjusts _offset so local_tick ≈ server_tick + 1
##   (one tick of prediction ahead).
## • All input frames, snapshots and reconciliation use THIS tick,
##   never Engine.get_process_frames() or Time.get_ticks_msec() directly.
##
## Usage
## ──────
##   NetworkClock.tick              → current simulation tick (int)
##   NetworkClock.server_tick       → last known server tick (int)
##   NetworkClock.delta             → fixed tick delta (1 / TICK_RATE)
##   NetworkClock.set_server_tick(t)→ called by NetworkSyncManager on receipt

class_name NetworkClock
extends Node

# ── Constants ──────────────────────────────────────────────────────────────────

const TICK_RATE:       int   = 60        ## Simulation Hz — matches physics FPS
const TICK_DELTA:      float = 1.0 / TICK_RATE
const MAX_CLOCK_DRIFT: int   = 10        ## Ticks before hard re-sync

# ── Signals ────────────────────────────────────────────────────────────────────

signal ticked(tick: int)                 ## Fires every simulation tick

# ── Public Properties ──────────────────────────────────────────────────────────

var tick:        int   = 0   ## Local simulation tick (prediction-adjusted)
var server_tick: int   = 0   ## Last authoritative tick received from server
var delta:       float = TICK_DELTA
var rtt_ms:      int   = 0   ## Round-trip time in milliseconds (for jitter calc)

# ── Private ────────────────────────────────────────────────────────────────────

var _accumulator: float = 0.0
var _offset:      int   = 1   ## How many ticks ahead of server we run

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta_time: float) -> void:
	_accumulator += delta_time
	while _accumulator >= TICK_DELTA:
		_accumulator -= TICK_DELTA
		tick += 1
		ticked.emit(tick)


# ── Public API ─────────────────────────────────────────────────────────────────

## Called by NetworkSyncManager when a server state arrives with its tick.
func set_server_tick(s_tick: int) -> void:
	server_tick = s_tick
	var desired_local: int = s_tick + _offset
	var drift:         int = tick - desired_local

	if abs(drift) > MAX_CLOCK_DRIFT:
		# Hard re-sync: snap clock
		tick = desired_local
		if OS.is_debug_build():
			push_warning("[NetworkClock] Hard re-sync. drift=%d → tick=%d" % [drift, tick])
	elif drift > 1:
		# Running ahead — slow down by skipping a tick
		tick -= 1
	elif drift < -1:
		# Running behind — speed up by adding a tick
		tick += 1


## Set RTT estimate (for jitter compensation in PlayerReplica).
func update_rtt(rtt_milliseconds: int) -> void:
	rtt_ms = rtt_milliseconds


## Ticks → seconds.
func ticks_to_seconds(ticks: int) -> float:
	return float(ticks) * TICK_DELTA


## How many ticks to buffer for interpolation (based on RTT).
func interpolation_buffer_ticks() -> int:
	var half_rtt_ticks: int = int(ceil(float(rtt_ms) / 1000.0 / TICK_DELTA * 0.5))
	return clampi(half_rtt_ticks + 2, 2, 12)
