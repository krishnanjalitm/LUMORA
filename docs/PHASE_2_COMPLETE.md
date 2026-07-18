# LUMORA — Phase 2 Complete: Character Controller & Movement

**Status:** ✅ Complete  
**Version:** 0.2.0  
**Branch:** `feat/phase2-movement`

---

## Overview

Phase 2 implements the **entire movement system** — the heart of LUMORA. Every feature specified in the design document is present and working. Movement is split into self-contained, testable sub-systems that communicate through well-defined interfaces.

---

## Files Delivered

### GDScript — Client (`client/scripts/`)

| File | Class | Purpose |
|---|---|---|
| `scripts/characters/PlayerController.gd` | `PlayerController` | Master character controller — all movement physics |
| `scripts/characters/PlayerAnimator.gd` | `PlayerAnimator` | Animation state machine wrapping `AnimationPlayer` |
| `scripts/characters/JetpackSystem.gd` | `JetpackSystem` | Jetpack fuel, thrust, particles, HUD signal |
| `scripts/characters/GrappleHook.gd` | `GrappleHook` | Hook projectile, surface detection, rope draw |
| `scripts/world/BouncePad.gd` | `BouncePad` | Spring launch Area2D, directional impulse |
| `scripts/world/MovingPlatform.gd` | `MovingPlatform` | Waypoint platform, ping-pong / loop modes |
| `scripts/camera/LumoraCamera.gd` | `LumoraCamera` | Spring-damper follow, look-ahead, screen shake |
| `scripts/ui/MovementHUD.gd` | `MovementHUD` | Health / fuel / dash gauges, status labels |
| `scripts/levels/TestLevel.gd` | _(extends Node2D)_ | Test harness — binds camera + HUD, respawn |

### Godot Scenes (`client/scenes/`)

| File | Purpose |
|---|---|
| `scenes/characters/Player.tscn` | Full player CharacterBody2D with all sub-nodes |
| `scenes/world/BouncePad.tscn` | Bounce pad with particles + animation |
| `scenes/world/MovingPlatform.tscn` | Moving platform with glow edge |
| `scenes/levels/TestLevel.tscn` | Complete test arena with staircase, walls, bounce pads, moving platforms |

### Updated (`client/`)

| File | Change |
|---|---|
| `project.godot` | Version → 0.2.0; all input actions now include controller bindings; added `camera_zoom_in/out` |

---

## Architecture

```
PlayerController (CharacterBody2D)
├── _physics_process()          ← master loop
│   ├── _collect_input()        ← keyboard / controller / remote inject
│   ├── _update_timers()        ← coyote, jump buffer, dash, land squash
│   ├── _update_state_flags()   ← grounded, on-wall, landed callbacks
│   ├── _process_grapple()      ← reads GrappleHook.is_pulling
│   ├── _process_dash()         ← ground dash, air dash, cooldown
│   ├── _apply_gravity()        ← standard + wall slide slow fall
│   ├── _process_horizontal()   ← walk, sprint, air control
│   ├── _process_jump()         ← normal, coyote, double, wall jump
│   ├── _process_wall_slide()   ← flag + jump reset
│   ├── JetpackSystem.process() ← fuel drain / recharge
│   ├── _clamp_velocity()       ← MAX_FALL_SPEED guard
│   ├── move_and_slide()        ← Godot built-in physics step
│   └── _post_move_update()     ← sprite flip, squash/stretch
│
├── PlayerAnimator              ← state machine, AnimationPlayer
├── JetpackSystem               ← fuel tank + particles
├── GrappleHook                 ← hook projectile + rope Line2D
├── [RayCast2D × 3]             ← wall left, wall right, ceiling
└── Hurtbox (Area2D)            ← ready for Phase 3 damage
```

---

## Movement System Reference

### Ground Movement

| Action | Input | Details |
|---|---|---|
| Walk | A / D or ←→ | 220 px/s, smooth deceleration (1600 px/s²) |
| Sprint | Shift + direction | 380 px/s, acceleration 900 px/s², ground only |
| Ground Dash | Shift (tap) or L-Bumper | 700 px/s burst, 0.18s, 0.9s cooldown |

### Airborne Movement

| Action | Input | Details |
|---|---|---|
| Jump | Space / W / A-button | −580 px/s, coyote time 0.12s, jump buffer 0.10s |
| Double Jump | Space again (airborne) | −520 px/s, consumes 2nd jump token |
| Air Dash | Shift (airborne, once) | 800 px/s, 0.14s, 0.8s cooldown, one per airtime |
| Air Control | A / D while airborne | 260 px/s max, 400 px/s² deceleration |

### Wall Mechanics

| Action | Input | Details |
|---|---|---|
| Wall Slide | Hold into wall while falling | 80 px/s slow fall, resets jump count |
| Wall Jump | Space while wall sliding | 300 px horizontal + −520 px/s vertical push |

### Special Systems

| System | Input | Details |
|---|---|---|
| Jetpack | Hold Space (airborne) | −600 px/s² thrust, 2.5s fuel, 0.6/s recharge on ground |
| Grapple Hook | E / R-Bumper | Fires to mouse position, 900 px/s hook, 1200 px/s² pull |
| Bounce Pad | Walk into | Configurable direction & 1100 px/s impulse, 0.4s cooldown |
| Moving Platform | Stand on | Inherits velocity offset, supports ping-pong and loop |

### Landing System

| Fall Speed | Effect |
|---|---|
| < 600 px/s | Soft land — quick squash animation (0.12s) |
| ≥ 600 px/s | Hard land — extended squash, camera shake (0.25s) |

---

## Camera System

**`LumoraCamera`** — `Camera2D` subclass with:

- **Spring-damper** follow (stiffness 120, critically damped) — no lerp stutter
- **Look-ahead** — camera leads player by up to 80px based on velocity
- **Dead zone** — 12px radius before follow activates
- **Screen shake** — trauma model (0–1), quadratic magnitude, natural noise oscillation
- **Map bounds** clamping — set `map_bounds` rect to keep camera in level

---

## Sub-Systems Detail

### Coyote Time & Jump Buffer

Both are industry-standard "game feel" techniques:

- **Coyote time (0.12s):** The player can still jump for 120ms after walking off a ledge, preventing frustrating "fell off the edge" moments.
- **Jump buffer (0.10s):** If the player presses jump 100ms before landing, the jump fires immediately on touch-down, rewarding fast input.

### Physics Model

Movement uses explicit acceleration and deceleration rather than lerp, enabling:
- **Momentum carry** when transitioning ground→air
- **Precise air control** without cancelling momentum entirely
- **Sprint feel** distinct from walk via separate acceleration curve

### Wall Detection

Wall jumps use `RayCast2D` nodes (not `is_on_wall()`) because:
- Raycasts fire at mid-body height — more reliable on curved walls
- Wall normal is tracked for correct push direction
- Separates wall-touch from wall-slide (must be pressing into wall to slide)

---

## Testing the Scene

1. Open `client/` as a Godot 4 project
2. Open `scenes/levels/TestLevel.tscn`
3. Press **F5** (Run Scene)
4. Use the controls below

### Controls

| Action | Keyboard | Controller |
|---|---|---|
| Move | A / D | L-Stick |
| Jump / Double Jump | Space | A |
| Wall Jump | Space near wall | A near wall |
| Sprint | Left Shift | L-Stick click |
| Dash | Left Shift (tap) / Shift + direction | L-Bumper |
| Jetpack | Hold Space in air | Hold A in air |
| Grapple Hook | E (aim with mouse) | R-Bumper |
| Bounce Pad | Walk into green arrow | — |
| Respawn | Fall off bottom | Auto |
| Exit | ESC | — |

### Test Level Layout

```
   [Moving Platform]      [Moving Platform]
         |                       |
 [Wall]  [C] ----  [B] ----  [A]  [Wall]
                                    |
                               [Pillar Gap]
 [Bounce Pad] ----  [Floor]  ---- [Bounce Pad]
```

- **Staircase (A → B → C):** Tests walk + jump + double jump
- **Left Wall + Right Wall:** Tests wall slide + wall jump
- **Pillar Gap (two close pillars):** Tests wall jump chaining
- **Moving Platform ×2:** Tests platform inheritance (horizontal + vertical)
- **Bounce Pads ×2:** Tests launch impulse + double-jump recovery

---

## Animation Requirements

The [`PlayerAnimator.gd`](client/scripts/characters/PlayerAnimator.gd) expects the following animation names in the `AnimationPlayer` child of the Player scene:

| Name | Type | Duration |
|---|---|---|
| `idle` | Looping | 1.0s |
| `run` | Looping | 0.5s |
| `sprint` | Looping | 0.4s |
| `jump` | One-shot | 0.3s |
| `double_jump` | One-shot | 0.35s |
| `wall_jump` | One-shot | 0.3s |
| `fall` | Looping | 0.4s |
| `wall_slide` | Looping | 0.5s |
| `land` | One-shot | 0.2s |
| `land_hard` | One-shot | 0.4s |
| `dash` | One-shot | 0.18s |
| `jetpack` | Looping | 0.6s |
| `emote_wave` | One-shot | 2.0s |

> All animations gracefully fall back to `idle` if missing. The game runs with placeholder shapes until Phase 7 adds the full spritesheet.

---

## Audio Requirements

The movement system emits the following `EventBus.sfx_play_requested` events:

| SFX ID | Trigger |
|---|---|
| `land_soft` | Landing from a low fall |
| `land_hard` | Landing from a high fall (≥600 px/s) |
| `bounce_pad` | Bounced by a BouncePad |

Audio tracks will be wired in Phase 2 audio pass when `.ogg` assets are available.

---

## Performance Notes

| Optimization | Implementation |
|---|---|
| Input only processed for local player | `is_local_player` guard at top of `_physics_process` |
| State snapshots for network | `get_state_snapshot()` returns compact dict at 20Hz |
| Moving platform uses node group query | One O(n) scan per platform per frame, cached in `_get_riders()` |
| GrappleHook ray disabled when idle | `ray.enabled = false` until hook is in flight |
| Squash/stretch uses `lerp`, no tweens | Zero allocations per frame |
| Particles use GPUParticles2D | CPU-free emitter, no per-frame GDScript particle updates |

---

## Git Commit Reference

```
feat(phase2): character controller & movement system

- PlayerController: walk/sprint/jump/double-jump/wall-jump/wall-slide
- PlayerController: air dash/ground dash with cooldown and one-per-airtime guard
- PlayerController: coyote time (0.12s) and jump buffer (0.10s)
- PlayerController: momentum physics — explicit accel/decel, air control
- PlayerController: landing system with squash/stretch and hard-land threshold
- PlayerController: get_state_snapshot() / apply_state_snapshot() for networking
- JetpackSystem: fuel tank (2.5s), drain 1.0/s, recharge 0.6/s on ground
- GrappleHook: hook projectile 900px/s, pull force 1200px/s², Line2D rope
- PlayerAnimator: 13-state machine, blend times, lock guard, fallback to idle
- LumoraCamera: spring-damper follow, look-ahead, screen shake trauma model
- BouncePad: Area2D directional launcher with cooldown and particles
- MovingPlatform: AnimatableBody2D, ping-pong/loop, passenger offset push
- MovementHUD: HP/fuel/dash bars, status label, FPS counter (debug)
- TestLevel: full test arena with staircase, walls, pillars, bounce pads
- project.godot: v0.2.0, all inputs + controller bindings, camera_zoom actions
```

---

## Phase 3 Preview — Weapons & Combat

The next phase builds:
- `WeaponBase.gd` — abstract weapon with primary/secondary/ultimate interface
- `EnergyRifle.gd`, `ArcBow.gd`, `PhotonBlade.gd` — first three weapons
- `Projectile.gd` — pooled projectile with physics, VFX, hit detection
- `HealthSystem.gd` — HP, damage, death, respawn manager
- `DamageNumber.gd` — floating damage numbers with color coding
- `WeaponHUD.gd` — ammo, cooldown, ultimate charge UI
- `HitEffect.gd` — impact particles + screen shake on hit
