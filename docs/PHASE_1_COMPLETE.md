# LUMORA — Phase 1 Complete: Project Setup & Architecture

**Status:** ✅ Complete  
**Date:** 2025  
**Branch:** `main`

---

## What Was Built in Phase 1

Phase 1 establishes the entire project foundation. Every subsequent phase builds on top of this.

---

### 1. Godot 4 Client

| File | Purpose |
|---|---|
| `client/project.godot` | Engine config — autoloads, input map, render settings, physics layers |
| `scripts/autoloads/GameManager.gd` | Global state machine (Boot → MainMenu → Lobby → InGame → Results) |
| `scripts/autoloads/EventBus.gd` | Decoupled signal relay with 70+ typed signals |
| `scripts/autoloads/NetworkManager.gd` | ENet + WebSocket client, reconnect with backoff |
| `scripts/autoloads/AudioManager.gd` | Music crossfade, SFX object pool (32 players), per-bus volume |
| `scripts/autoloads/SceneManager.gd` | Animated scene transitions (fade, flash, wipe) |
| `scripts/autoloads/PlayerData.gd` | Local profile cache — XP, cosmetics, avatar, stats |
| `scripts/autoloads/SettingsManager.gd` | Graphics, audio, gameplay, accessibility settings |
| `scripts/utilities/LumoraConstants.gd` | All constants, enums (elements, weapons, maps, ranks) |
| `scripts/utilities/MathUtils.gd` | Spring-damper, magnitude clamp, angle lerp, formatters |
| `assets/shaders/LumoraCelShader.gdshader` | Anime cel shading — 2 shadow bands + rim light + saturation |
| `assets/shaders/LumoraOutlineShader.gdshader` | 8-tap outline shader with animated pulse |
| `assets/shaders/LumoraBloomShader.gdshader` | Screen-space bloom/glow post-processing |

---

### 2. Node.js Backend Server

| File | Purpose |
|---|---|
| `src/index.js` | Entry point — Express + Socket.IO + MongoDB bootstrap |
| `src/app.js` | Express app with security middleware stack |
| `src/database/connection.js` | MongoDB Atlas with retry + event listeners |
| `src/database/models/Player.js` | Full player schema (avatar, cosmetics, progression, stats) |
| `src/auth/authController.js` | Register, login, refresh, logout, OAuth callback |
| `src/auth/authRoutes.js` | `/api/auth/*` with rate limiting |
| `src/matchmaking/matchmakingService.js` | ELO-bracket queue, auto-match formation, ELO calculator |
| `src/lobby/lobbyService.js` | In-memory lobby CRUD, room codes, auto-cleanup |
| `src/game/socketServer.js` | Socket.IO — lobby sync, matchmaking WS, chat, ping |
| `src/progression/progressionController.js` | XP, leaderboard, battle pass, missions |
| `src/customization/customizationController.js` | Shop catalog, purchase, equip, avatar patch |
| `src/ai/aiController.js` | AI avatar proxy (contract defined, pipeline in Phase 6) |
| `src/middleware/authGuard.js` | JWT verification middleware |
| `src/middleware/errorHandler.js` | Global error handler (Mongoose, JWT, generic) |
| `src/utils/logger.js` | Winston structured logger with daily rotation |

---

### 3. Infrastructure

| File | Purpose |
|---|---|
| `docker-compose.yml` | Server + MongoDB containers |
| `server/Dockerfile` | Multi-stage Alpine production image |
| `.github/workflows/ci.yml` | GitHub Actions — lint, test, Docker build |

---

## Architecture Decisions

### Why EventBus instead of direct node references?
Godot scenes are loaded and unloaded dynamically. Direct `$NodePath` references break when a scene is freed. The EventBus (a singleton) lets the HUD respond to player death without knowing where the player is in the scene tree.

### Why ENet + WebSocket (dual networking)?
- **ENet** (UDP-based): For game session packets (position, input). Low latency, unreliable delivery, 60Hz. Godot has native ENet support.
- **WebSocket**: For lobby, chat, matchmaking, auth. Reliable, works through browser. Socket.IO adds reconnect + room management.

### Why in-memory queues for Phase 1?
Phase 1 is single-server. The matchmaking service is an EventEmitter singleton — clean to test, easy to replace with Redis pub/sub in Phase 10 for horizontal scaling.

### Why not pixel art?
LUMORA is explicitly cel-shaded anime. The custom GLSL shaders (`LumoraCelShader.gdshader`) are the visual backbone — they work on vector sprites and high-resolution art equally.

---

## Phase 2 Preview — Character Controller & Movement

The next phase builds:
- `Player.gd` — Full character controller with coyote time, jump buffer, wall slide, double jump, air dash, ground dash, jetpack, grappling hook
- `PlayerAnimator.gd` — Animation state machine (idle/run/jump/fall/dash/wall-slide/land)
- `MainMenu.tscn` — Glassmorphism main menu with animated background and character idle
- `HUD.tscn` — Professional in-game heads-up display
- `Camera2D` — Spring-damper follow with screen shake

---

## Git Commit Reference

```
feat(phase1): initial project setup and architecture

- Godot 4 project.godot with autoloads, input map, physics layers
- GameManager: global state machine with State enum and match lifecycle
- EventBus: 70+ decoupled signals across all game systems
- NetworkManager: ENet + WebSocket client with reconnect backoff
- AudioManager: music crossfade + SFX object pool
- SceneManager: animated scene transitions (fade/flash/wipe)
- PlayerData: local profile cache with XP, cosmetics, avatar
- SettingsManager: graphics/audio/controls persisted to user://
- LumoraConstants: all enums, constants, map/weapon/rank definitions
- MathUtils: spring-damper, angle lerp, number formatters
- Three GLSL shaders: cel shade, outline, bloom
- Node.js server: Express + Socket.IO + MongoDB Atlas
- Player model: full schema (avatar, cosmetics, stats, progression)
- Auth: register/login/refresh/logout + Google/Discord OAuth routes
- Matchmaking: ELO-bracket queue with expansion over wait time
- Lobby: in-memory service with room codes, ready system
- Progression: XP, leaderboard, battle pass, missions
- Customization: shop catalog, purchase, equip, avatar patch
- AI avatar: endpoint contract defined (pipeline in Phase 6)
- Docker: multi-stage server image + compose
- CI: GitHub Actions pipeline (lint, test, Docker build)
```
