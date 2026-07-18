# LUMORA — Phase 4 Complete: Online Multiplayer

**Status:** ✅ Complete  
**Version:** 0.4.0  
**Branch:** `feat/phase4-multiplayer`

---

## Overview

Phase 4 implements a complete **server-authoritative real-time multiplayer system** for LUMORA using Godot 4's ENet multiplayer layer. The system supports 2–8 players per room, room codes, client prediction, server reconciliation, and graceful disconnect/reconnect handling.

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                        CLIENT (Godot 4)                         │
│                                                                  │
│  PlayerController ──→ ClientPrediction ──→ InputSerializer      │
│       ↑                     │ (17-byte frames, 20 Hz)            │
│       │             NetworkSyncManager.send_input()              │
│       │                     │                                    │
│  ServerReconciliation ←─── SnapshotBuffer ←── WorldState bytes  │
│       │                                              │            │
│  PlayerReplica[N] ←── interpolate() ← push_snapshot()           │
│                                                      │            │
│  RoomManager (WS) ←────────────────── NetworkClock  │            │
│  NetworkedSpawner                    (60 Hz ticks)  │            │
│  GameSession (host only)                            │            │
└─────────────────────────────────────────────────────┼───────────┘
                     WebSocket (JSON)   ENet (binary)  │
┌─────────────────────────────────────────────────────┼───────────┐
│                        SERVER (Node.js)             │            │
│                                                     │            │
│  socketServer.js ──→ gameSessionHandler.js         │            │
│  lobbyService ──→ match_starting → activeSessions  │            │
│  inputValidator.js (sanity check decoded inputs)   │            │
│  lagCompensator.js (AABB rewind, 64-tick history)  │            │
└─────────────────────────────────────────────────────────────────┘
```

### Transport Layers

| Transport | Protocol | Rate | Purpose |
|---|---|---|---|
| ENet channel 0 | unreliable_ordered | 20 Hz | Input frames (client → server) |
| ENet channel 1 | reliable | event-driven | Weapon fire, damage, death, spawn |
| ENet channel 2 | unreliable_ordered | 60 Hz | World state broadcast (server → all) |
| WebSocket | JSON | event-driven | Lobby, room codes, session info, chat |

---

## Files Delivered

### GDScript — Client Networking

| File | Class | Purpose |
|---|---|---|
| `scripts/networking/NetworkClock.gd` | `NetworkClock` | Autoload — 60 Hz tick clock synchronized with server |
| `scripts/networking/InputSerializer.gd` | `InputSerializer` | 17-byte binary encode/decode, batch support |
| `scripts/networking/SnapshotBuffer.gd` | `SnapshotBuffer` | 64-slot ring buffer — server + prediction snapshots |
| `scripts/networking/ClientPrediction.gd` | `ClientPrediction` | Sample input → simulate → store prediction each tick |
| `scripts/networking/ServerReconciliation.gd` | `ServerReconciliation` | Diff server state → blend / rewind + re-simulate |
| `scripts/networking/PlayerReplica.gd` | `PlayerReplica` | Remote player — interpolation between snapshot buffer entries |
| `scripts/networking/NetworkSyncManager.gd` | `NetworkSyncManager` | Autoload — central orchestrator, all RPC entry points |
| `scripts/networking/RoomManager.gd` | `RoomManager` | Autoload — create/join/leave/ready room via WebSocket |
| `scripts/networking/NetworkedSpawner.gd` | `NetworkedSpawner` | Autoload — spawn local player or remote replica |
| `scripts/networking/GameSession.gd` | `GameSession` | Autoload — server-side match state + binary serializer |
| `scripts/levels/MultiplayerTest.gd` | _(scene script)_ | Phase 4 test harness |

### GDScript — Updated

| File | Change |
|---|---|
| `scripts/characters/PlayerController.gd` | Added `simulate_tick()` and `get_current_input()` for reconciliation re-sim |

### Godot Scenes

| File | Purpose |
|---|---|
| `scenes/levels/MultiplayerTest.tscn` | 8-player test arena with spawn points + debug HUD |
| `scenes/networking/PlayerReplica.tscn` | Remote player visual with health bar + status icons |

### Server-Side (Node.js)

| File | Purpose |
|---|---|
| `server/src/game/gameSessionHandler.js` | /game namespace — session signalling, kill feed, match end, XP persist |
| `server/src/game/lagCompensator.js` | 64-tick AABB history, Liang-Barsky intersection, rewind check |
| `server/src/game/inputValidator.js` | Validate + sanitise decoded input frames (anti-cheat) |
| `server/src/utils/constants.js` | Server-side game constants (mirrors LumoraConstants.gd) |

### Updated Server

| File | Change |
|---|---|
| `server/src/game/socketServer.js` | Registered `registerGameHandlers` (Phase 4 /game namespace) |

### Updated Config

| File | Change |
|---|---|
| `client/project.godot` | v0.4.0; 5 new autoloads: NetworkClock, NetworkSyncManager, RoomManager, NetworkedSpawner, GameSession |

---

## Key Design Decisions

### Server Authority
All game state lives on the server (or ENet host peer). Clients send **only inputs**, never positions or damage. The server verifies every action and broadcasts the canonical world state.

### Client Prediction (Gabriel Gambetta model)
1. Sample input → encode as 17-byte frame
2. Run local physics simulation (same code as `PlayerController._physics_process`)
3. Store predicted state in `SnapshotBuffer`
4. Send input batch (+ 2 redundant previous frames) to server
5. When server snapshot arrives, compare at matching tick

### Server Reconciliation
- **Error < 3 px**: smooth blend via correction velocity — player never teleports
- **Error 3–80 px**: medium blend + velocity correction
- **Error > 80 px**: hard snap to server position + re-simulate all inputs from that tick

### Input Encoding
Each frame is 17 bytes flat binary:
```
[flags:u8][analog_x:s16][analog_y:s16][tick:u32][aim_x:f32][aim_y:f32]
```
Batch packets include 3 redundant frames, making the system resilient to up to 66% packet loss before a missed input causes a hiccup.

### Remote Player Interpolation
`PlayerReplica` maintains a 4-snapshot buffer and renders at `server_tick - delay_ticks`. When two snapshots straddle the render time, it linearly interpolates. When only one is available, it extrapolates velocity (capped at 250ms to prevent rubber-banding).

### Clock Synchronisation
`NetworkClock` runs at 60 Hz locally and adjusts by ±1 tick when drift exceeds 1. If drift > 10 ticks it performs a hard re-sync. The client runs **exactly 1 tick ahead** of the server to ensure input arrives before the server needs it.

### Lag Compensation
`lagCompensator.js` on the server stores a 64-tick (≈1.07s) AABB history per player. When a melee/hitscan hit arrives, it rewinds the target hitbox to the tick the client fired and performs a point-in-AABB or Liang-Barsky line-segment test.

### Room Codes
6-character alphanumeric codes (generated in `lobbyService.js`). Flow:
```
Host:  create_room()  → WS lobby:create → server → { code: "ABC123" }
Guest: join_room("ABC123") → WS lobby:join → all players see lobby:state
Ready: all players ready → server match_starting → game:session_info (ENet details)
ENet:  host_game() / join_game() → prediction + reconciliation starts
```

### Graceful Disconnect
- Client disconnect: server notifies all peers via `game:player_disconnected`
- `NetworkedSpawner.despawn_remote_player(id)` removes the replica
- Client reconnect: sends `game:reconnect` with session ID → receives `game:session_info` again → re-joins ENet room
- If host disconnects: server selects new host (host migration in Phase 5 lobby)

---

## Autoload Boot Order

The 5 new autoloads must load **after** the 7 Phase 1–3 autoloads. In `project.godot`:
```
GameManager, NetworkManager, AudioManager, SceneManager, PlayerData, EventBus, SettingsManager
ProjectilePool, DamageNumberPool, HitEffectPool     (Phase 3)
NetworkClock, NetworkSyncManager, RoomManager, NetworkedSpawner, GameSession   (Phase 4)
```

`NetworkSyncManager` depends on `NetworkClock`, `RoomManager`, and `NetworkedSpawner` which must be ready before it calls `.connect()`. Since autoloads load top-to-bottom, the order above guarantees this.

---

## Testing Instructions

### Prerequisites

1. Two machines (or two Godot editor instances) on the same LAN / localhost
2. Node.js server running: `cd server && npm run dev`
3. `.env` with `JWT_SECRET`, `MONGODB_URI`, `ENET_HOST_IP=127.0.0.1`, `ENET_HOST_PORT=7777`

### Local 2-Player Test

**Terminal 1 — Server:**
```bash
cd server
npm run dev
# → LUMORA server running on port 3000
```

**Instance 1 — Host:**
```
1. Open Godot → Run MultiplayerTest.tscn
2. Press H → Room created, code printed in output
3. Press R to set ready
```

**Instance 2 — Guest:**
```
1. Open second Godot instance → Run MultiplayerTest.tscn
2. Set env: LUMORA_TEST_CODE=<code from Instance 1>
3. Press J → Joins room
4. Press R to set ready
5. Both ready → match starts → ENet connects
```

**Expected results:**
- Player 1 sees Player 2 as a `PlayerReplica` moving with smooth interpolation
- Player 2 sees Player 1 the same way
- Firing weapons: projectiles appear on both screens
- Ping label updates every 2s
- Tick drift stays within ±2

### Latency Simulation Test (Linux / macOS)
```bash
# Add 50ms artificial latency on loopback
tc qdisc add dev lo root netem delay 50ms 10ms

# Run the 2-player test above
# Expect: drift compensates, no rubber-banding

# Remove
tc qdisc del dev lo root
```

### Disconnect/Reconnect Test
1. While 2 players are in match, kill Instance 2 process
2. Instance 1 should print "Peer disconnected: 2" and replica disappears
3. Restart Instance 2 with same room code + press J
4. Instance 2 reconnects → replica reappears on Instance 1

---

## Environment Variables (Phase 4 additions)

```bash
# .env additions
ENET_HOST_IP=0.0.0.0       # Bind address for ENet server
ENET_HOST_PORT=7777         # ENet UDP port (open in firewall)
```

---

## Git Commit Reference

```
feat(phase4): real-time online multiplayer

- NetworkClock: 60 Hz server-synchronized tick clock, drift correction
- InputSerializer: 17-byte binary frame (flags+analog+tick+aim), batch encode/decode
- SnapshotBuffer: 64-slot ring buffer (server + prediction snapshots)
- ClientPrediction: tick-driven input → simulate → store → broadcast (20 Hz)
- ServerReconciliation: 3-threshold diff (blend/rewind+re-sim), smooth correction
- PlayerReplica: 4-snapshot interpolation buffer, extrapolation fallback, health bar
- NetworkSyncManager: autoload orchestrator, all RPC entry points, 3 ENet channels
- RoomManager: create/join/leave/ready rooms via WS, 6-char code flow
- NetworkedSpawner: spawn local PlayerController or remote PlayerReplica
- GameSession: binary world-state serialiser (26 bytes/player), authoritative tick loop
- PlayerController: simulate_tick() + get_current_input() for re-simulation
- gameSessionHandler.js: /game namespace, session brokering, kill feed, XP persist
- lagCompensator.js: 64-tick AABB history, Liang-Barsky hit check
- inputValidator.js: decode sanity check, batch validation, macro detection
- MultiplayerTest.tscn: 8-player arena with spawn points + debug HUD
- PlayerReplica.tscn: remote player scene with health bar + status icons
- project.godot: v0.4.0, 5 new networking autoloads
- socketServer.js: registerGameHandlers wired for Phase 4
```

---

## Phase 5 Preview — Lobby System

The next phase implements the full **pre-match lobby UI and flow**:
- `LobbyScene.tscn` — glassmorphism lobby with player cards
- `PlayerCard.gd` — avatar preview, ready badge, latency indicator
- `LobbyController.gd` — countdown timer, mode selection, map vote
- `RoomBrowser.gd` — list of public rooms, join by code UI
- `LobbyHUD.gd` — integrated weapon/character preview
- Host migration when original host disconnects
- Spectator slot support
- Party system (invite friends before queuing)
