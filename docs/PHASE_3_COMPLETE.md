# LUMORA — Phase 3 Complete: Weapons & Combat

**Status:** ✅ Complete  
**Version:** 0.3.0  
**Branch:** `feat/phase3-weapons`

---

## Overview

Phase 3 implements the complete **weapons and combat system** for LUMORA. All 8 weapons are fully implemented with primary attacks, secondary attacks, ultimate abilities, unique VFX colors, SFX event IDs, status effects, and balanced gameplay values.

---

## Architecture

```
PlayerController
└── WeaponSlot                    ← manages equipped weapon
    └── WeaponBase (active)       ← abstract contract
        └── [EnergyRifle, ArcBow, ...]  ← 8 concrete weapons

PlayerController
├── HealthSystem                  ← HP, damage, death, respawn
└── StatusEffectManager           ← Burn, Freeze, Slow, Shock, ...

Combat Pipeline:
  Input → PlayerController._input.fire_* 
        → WeaponSlot.process_weapons()
        → WeaponBase.try_primary/secondary/ultimate()
        → ProjectilePool.fire(config, pos)
        → Projectile._physics_process() → Area2D collision
        → HealthSystem.take_damage()
        → EventBus.damage_dealt → DamageNumberPool.spawn()
        → EventBus.weapon_hit  → HitEffectPool.spawn()

Autoloads (added):
  ProjectilePool   — 128-slot object pool for Projectile nodes
  DamageNumberPool — 40-slot object pool for floating damage text
  HitEffectPool    — 32-slot object pool for impact particle bursts
```

---

## Files Delivered

### GDScript — Combat Core

| File | Class | Purpose |
|---|---|---|
| `scripts/combat/HealthSystem.gd` | `HealthSystem` | HP, invincibility frames, death, respawn |
| `scripts/combat/StatusEffect.gd` | `StatusEffect` | Data container for BURN/FREEZE/SLOW/SHOCK/KNOCKBACK/VOID_MARK/BLINDED |
| `scripts/combat/StatusEffectManager.gd` | `StatusEffectManager` | Tick effects, apply DoT, expose speed_multiplier & is_immobilized |
| `scripts/combat/Projectile.gd` | `Projectile` | Pooled Area2D projectile — movement, gravity, pierce, explosion, status |
| `scripts/combat/ProjectilePool.gd` | `ProjectilePool` | Autoload — 128 pre-warmed projectile instances |
| `scripts/combat/HitEffectPool.gd` | `HitEffectPool` | Autoload — particle burst pool, element-colored |

### GDScript — Weapons

| File | Class | Element | Style |
|---|---|---|---|
| `scripts/weapons/WeaponBase.gd` | `WeaponBase` | — | Abstract contract + cooldowns + ultimate energy |
| `scripts/weapons/WeaponSlot.gd` | `WeaponSlot` | — | Equip/switch + input routing + kill energy |
| `scripts/weapons/EnergyRifle.gd` | `EnergyRifle` | Lightning | Fast ranged, burst secondary, pierce beam ultimate |
| `scripts/weapons/ArcBow.gd` | `ArcBow` | Wind | Arc projectile, homing charged arrow, 8-arrow fan ultimate |
| `scripts/weapons/PhotonBlade.gd` | `PhotonBlade` | Light | 3-hit melee combo, blink strike, 360° Radiant Judgment |
| `scripts/weapons/GravityCannon.gd` | `GravityCannon` | Shadow | Explosive orb, gravity well, singularity ultimate |
| `scripts/weapons/WindLauncher.gd` | `WindLauncher` | Wind | Bouncy orb, cone push, hurricane + free-flight |
| `scripts/weapons/IceBlaster.gd` | `IceBlaster` | Ice | Slowing shard, ice wall, blizzard + freeze threshold |
| `scripts/weapons/FlameCannon.gd` | `FlameCannon` | Fire | Arc hitscan + burn DoT, charged molten shot, inferno wall |
| `scripts/weapons/VoidSpear.gd` | `VoidSpear` | Shadow | Piercing lance, bouncing throw, Eclipse shadow form |

### GDScript — UI

| File | Class | Purpose |
|---|---|---|
| `scripts/ui/DamageNumber.gd` | `DamageNumber` | Pooled floating damage text (white/yellow/red, crit flash) |
| `scripts/ui/DamageNumberPool.gd` | `DamageNumberPool` | Autoload — 40 pre-warmed DamageNumber nodes |
| `scripts/ui/WeaponHUD.gd` | `WeaponHUD` | Weapon name, element badge, ammo, cooldowns, ultimate bar, status icons |

### Godot Scenes

| File | Purpose |
|---|---|
| `scenes/combat/Projectile.tscn` | Pooled projectile with trail, hit burst, light |
| `scenes/combat/HitEffect.tscn` | Impact particle burst with glow |
| `scenes/ui/DamageNumber.tscn` | Floating damage label node |

### Modified

| File | Change |
|---|---|
| `scripts/characters/PlayerController.gd` | Phase 3 nodes wired: HealthSystem, StatusEffectManager, WeaponSlot; combat input; speed modifiers |
| `scripts/autoloads/EventBus.gd` | 11 new Phase 3 signals |
| `scenes/characters/Player.tscn` | Added HealthSystem, StatusEffectManager, WeaponSlot nodes; Hurtbox group tag |
| `project.godot` | v0.3.0; 3 new autoloads: ProjectilePool, DamageNumberPool, HitEffectPool |

---

## Weapon Reference

### Energy Rifle — Lightning
| Attack | Mechanics | Damage | Cooldown |
|---|---|---|---|
| Primary | Fast single projectile, no gravity | 14 | 0.14s |
| Secondary | 3-round burst, slight spread | 28×3 | 1.6s |
| Ultimate | Overcharge beam — pierce 8, Shock 1.5s | 70 | Ultimate bar |

### Arc Bow — Wind
| Attack | Mechanics | Damage | Cooldown |
|---|---|---|---|
| Primary | Arc-gravity arrow | 22 | 0.55s |
| Secondary | Homing charged arrow (0.6s track) | 48 | 1.8s |
| Ultimate | 8-arrow fan, Slow 2.5s on all hits | 18×8 | Ultimate bar |

### Photon Blade — Light (Melee)
| Attack | Mechanics | Damage | Cooldown |
|---|---|---|---|
| Primary | 3-hit combo (20/20/30 + knockback) | 20-30 | 0.38s |
| Secondary | Blink Strike — teleport + Blind 0.8s | 45 | 2.2s |
| Ultimate | 360° Radiant Judgment, Blind 1.5s | 55 AoE | Ultimate bar |

### Gravity Cannon — Shadow
| Attack | Mechanics | Damage | Cooldown |
|---|---|---|---|
| Primary | Slow orb, 100px explosion on impact | 35 | 1.2s |
| Secondary | Gravity well (2.5s pull, collapse burst) | 30 | 4.0s |
| Ultimate | Singularity — 1.2s pull + detonate + Void Mark | 80 | Ultimate bar |

### Wind Launcher — Wind
| Attack | Mechanics | Damage | Cooldown |
|---|---|---|---|
| Primary | Bouncy orb, knockback on hit | 28 | 0.65s |
| Secondary | Cone push (no damage, 700px/s force) | 0 | 3.0s |
| Ultimate | 12-orb hurricane + 3s free-flight | 16×12 | Ultimate bar |

### Ice Blaster — Ice
| Attack | Mechanics | Damage | Cooldown |
|---|---|---|---|
| Primary | Shard — Slow 50% for 1.8s | 12 | 0.18s |
| Secondary | Ice wall — blocks terrain for 3s | 0 | 5.0s |
| Ultimate | 5s blizzard (360° shards + freeze at 1.5s threshold) | 6/shard | Ultimate bar |

### Flame Cannon — Fire
| Attack | Mechanics | Damage | Cooldown |
|---|---|---|---|
| Primary | 90px arc hitscan + Burn 2.5s (8 dps) | 18 | 0.22s |
| Secondary | Charged molten shot, 60–130px explosion | 30–65 | 2.8s |
| Ultimate | 3s inferno wall at cursor, 2× burn inside | 18 dps | Ultimate bar |

### Void Spear — Shadow
| Attack | Mechanics | Damage | Cooldown |
|---|---|---|---|
| Primary | Piercing lance + Void Mark 3.5s (×1.4 amp) | 40 | 0.85s |
| Secondary | Bouncing throw (3 wall ricochets) | 25/hit | 3.5s |
| Ultimate | Eclipse — 2.5s shadow form, 2× rapid void shots | 40/shot | Ultimate bar |

---

## Status Effects

| Effect | Applied By | Mechanics |
|---|---|---|
| BURN | Flame Cannon, FlameCannon | Damage over time: 8–18 dps in 0.5s ticks |
| FREEZE | Ice Blaster (blizzard) | Immobilizes player for 1.5s |
| SLOW | Arc Bow, Ice Blaster | Reduces move speed by 50–55% |
| SHOCK | Energy Rifle (ultimate) | Immobilizes briefly, interrupts actions |
| KNOCKBACK | Wind Launcher (secondary) | One-shot velocity impulse |
| VOID_MARK | Void Spear, Gravity Cannon | Amplifies next hit by ×1.4 |
| BLINDED | Photon Blade | Visual flash effect, 0.8–1.5s |

---

## Ultimate Energy System

- Gain energy passively from dealing damage: **0.8% per damage point**
- Gain energy from kills: **25% per kill**
- Full bar = 100% (triggers "READY" flash on WeaponHUD)
- Each ultimate costs **100%** of the bar
- Energy persists across death (reset on match end)

---

## Damage Numbers

| Color | Condition |
|---|---|
| White | Normal hit |
| Yellow ✦ | Critical hit (8% base chance, ×1.75 multiplier) |
| Red | Heavy hit (≥50 damage) |

---

## Balance Philosophy

- **No pay-to-win**: all weapons are situationally equal; skill determines outcome
- **Melee vs Ranged**: PhotonBlade has highest single-hit but requires proximity; rifles have range but lower burst
- **Element effects never hard-counter**: Freeze lasts 1.5s max; Slow reduces to 45% speed (still mobile)
- **Ultimate cost balanced to ~30-60s of active play** at normal engagement pace
- **All cooldowns tuned so primary attack is always available** within 1.5s max

---

## SFX IDs (for AudioManager wiring in Phase 7)

```
sfx_rifle_fire          sfx_rifle_burst         sfx_rifle_ultimate
sfx_bow_fire            sfx_bow_charged         sfx_bow_ultimate
sfx_blade_slash_1/2/3   sfx_blade_blink         sfx_blade_ultimate
sfx_gravity_fire        sfx_gravity_well        sfx_gravity_ultimate
sfx_wind_fire           sfx_wind_push           sfx_wind_ultimate
sfx_ice_fire            sfx_ice_wall            sfx_ice_blizzard_start
sfx_flame_fire          sfx_molten_fire         sfx_inferno_start
sfx_void_lance_fire     sfx_void_throw          sfx_void_eclipse
sfx_hit_generic         sfx_explosion           sfx_ultimate_activate
sfx_burn_start          sfx_freeze              sfx_shock
sfx_land_soft           sfx_land_hard           sfx_bounce_pad
```

---

## Git Commit Reference

```
feat(phase3): weapons & combat system

- HealthSystem: HP, crit damage, invincibility frames, death, auto-respawn
- StatusEffect: 7 types (BURN, FREEZE, SLOW, SHOCK, KNOCKBACK, VOID_MARK, BLINDED)
- StatusEffectManager: DoT ticking, speed_multiplier, is_immobilized props
- Projectile: pooled Area2D — gravity, pierce, explosion, status application
- ProjectilePool: 128 pre-warmed instances autoload
- DamageNumberPool: 40 floating text nodes, white/yellow/red by damage
- HitEffectPool: 32 element-colored burst effects autoload
- WeaponBase: abstract class — cooldowns, ammo, reload, ultimate energy
- WeaponSlot: equip/switch/process_weapons, kill energy propagation
- EnergyRifle: rapid fire / burst / Overcharge beam (pierce 8 + Shock)
- ArcBow: arc arrow / homing charged / Storm Volley fan (Slow)
- PhotonBlade: 3-hit combo / Blink Strike / Radiant Judgment 360° AoE
- GravityCannon: explosive orb / gravity well / Singularity (pull+detonate)
- WindLauncher: bouncy orb / cone push / Hurricane (orbs + free-flight)
- IceBlaster: slowing shard / ice wall / Blizzard (freeze threshold)
- FlameCannon: arc hitscan Burn / charged molten shot / Inferno wall
- VoidSpear: piercing lance VoidMark / bouncing throw / Eclipse shadow form
- PlayerController: WeaponSlot integration, StatusEffect speed modifier
- EventBus: 11 new Phase 3 signals (weapon_fired, damage_dealt, etc.)
- Player.tscn: added HealthSystem, StatusEffectManager, WeaponSlot nodes
- project.godot: v0.3.0, ProjectilePool/DamageNumberPool/HitEffectPool autoloads
```

---

## Phase 4 Preview — Online Multiplayer

The next phase builds on the server foundation from Phase 1:
- `NetworkSyncManager.gd` — client-side prediction + server reconciliation
- `PlayerReplica.gd` — remote player snapshot interpolation
- `GameSession.gd` — authoritative match state on Node.js server
- `InputSerializer.gd` — binary input packet encoding for 20Hz broadcast
- ENet session handshake — spawn positions, match start/end sync
- Lag compensation — hitbox rewind for projectile registration
