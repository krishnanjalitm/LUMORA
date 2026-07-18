# LUMORA — Complete Project Documentation
## Version 1.0.0 — All 10 Phases Complete

> "Create Your Legend. Battle Beyond the Sky."

---

## Table of Contents
1. [Project Summary](#1-project-summary)
2. [Complete Folder Structure](#2-complete-folder-structure)
3. [Autoload Singletons](#3-autoload-singletons)
4. [Phase Completion Summary](#4-phase-completion-summary)
5. [Deployment Instructions](#5-deployment-instructions)
6. [Environment Variables](#6-environment-variables)
7. [Placeholder Assets](#7-placeholder-assets)
8. [API Reference](#8-api-reference)
9. [Git History](#9-git-history)

---

## 1. Project Summary

**LUMORA** is a premium free-to-play multiplayer 2D anime platform arena game built with:

| Layer | Technology |
|-------|-----------|
| Game Engine | Godot 4.2 (GDScript) |
| Backend | Node.js 20 + Express + Socket.IO |
| Database | MongoDB Atlas |
| Authentication | JWT + Google OAuth + Discord OAuth |
| Networking | ENet (game) + WebSocket (lobby/social) |
| AI | Replicate API / ComfyUI (Stable Diffusion) |
| Deployment | Docker + Nginx + GitHub Actions CI/CD |
| Cache/Queue | Redis |

**Business model:** Free-to-play. Cosmetics only. Never pay-to-win.

---

## 2. Complete Folder Structure

```
lumora/
├── client/                          ← Godot 4 project
│   ├── project.godot                ← v1.0.0, 18 autoloads registered
│   ├── assets/
│   │   ├── audio/
│   │   │   ├── music/               ← *.ogg tracks (see §7 Placeholders)
│   │   │   └── sfx/                 ← *.ogg sound effects
│   │   ├── fonts/                   ← .ttf / .otf
│   │   ├── shaders/
│   │   │   ├── LumoraCelShader.gdshader
│   │   │   ├── LumoraOutlineShader.gdshader
│   │   │   └── LumoraBloomShader.gdshader
│   │   └── textures/
│   │       ├── characters/          ← avatar sprite sheets
│   │       ├── weapons/             ← weapon sprites
│   │       ├── maps/                ← tile sets, parallax layers
│   │       ├── ui/                  ← icons, buttons, panels
│   │       └── effects/             ← particles, VFX
│   ├── scenes/
│   │   ├── lobby/
│   │   │   ├── LobbyWorld.tscn      ← Main scene (sky island)
│   │   │   ├── LobbyPlayer.tscn
│   │   │   ├── LobbyNPC.tscn
│   │   │   ├── LobbyPortal.tscn
│   │   │   └── LobbyPlayerReplica.tscn
│   │   ├── ui/
│   │   │   ├── UIManager.tscn       ← Screen stack autoload
│   │   │   └── screens/
│   │   │       ├── RoomBrowserScreen.tscn
│   │   │       ├── FriendsScreen.tscn
│   │   │       ├── ProfileScreen.tscn
│   │   │       ├── InventoryScreen.tscn
│   │   │       ├── ShopScreen.tscn
│   │   │       ├── BattlePassScreen.tscn
│   │   │       ├── AchievementsScreen.tscn
│   │   │       ├── LeaderboardScreen.tscn
│   │   │       ├── SettingsScreen.tscn
│   │   │       ├── PartyScreen.tscn
│   │   │       └── GlobalChatScreen.tscn
│   │   ├── characters/
│   │   │   └── Player.tscn          ← Combat player
│   │   ├── networking/
│   │   │   └── PlayerReplica.tscn
│   │   ├── levels/
│   │   │   ├── TestLevel.tscn
│   │   │   └── MultiplayerTest.tscn
│   │   ├── combat/
│   │   │   ├── Projectile.tscn
│   │   │   └── HitEffect.tscn
│   │   └── world/
│   │       ├── BouncePad.tscn
│   │       └── MovingPlatform.tscn
│   └── scripts/
│       ├── autoloads/               ← GameManager, NetworkManager, AudioManager,
│       │                              SceneManager, PlayerData, EventBus, SettingsManager
│       ├── ai/
│       │   ├── AvatarGenerator.gd   ← Autoload — job queue, polling
│       │   ├── AvatarEditorScreen.gd
│       │   └── AICoach.gd           ← Autoload — post-match tips
│       ├── camera/
│       │   └── LumoraCamera.gd      ← Spring-damper follow
│       ├── characters/
│       │   ├── PlayerController.gd  ← 15 movement features
│       │   ├── PlayerAnimator.gd
│       │   ├── JetpackSystem.gd
│       │   └── GrappleHook.gd
│       ├── combat/
│       │   ├── HealthSystem.gd
│       │   ├── StatusEffect.gd      ← 7 status types
│       │   ├── StatusEffectManager.gd
│       │   ├── Projectile.gd
│       │   ├── ProjectilePool.gd    ← Autoload
│       │   └── HitEffectPool.gd     ← Autoload
│       ├── customization/
│       │   ├── CharacterCustomizer.gd
│       │   ├── EmoteSystem.gd       ← Radial wheel, 9 emotes
│       │   └── CosmeticDatabase.gd  ← Autoload — 30+ items
│       ├── levels/
│       │   ├── TestLevel.gd
│       │   └── MultiplayerTest.gd
│       ├── lobby/
│       │   ├── LobbyWorld.gd
│       │   ├── LobbyPlayer.gd
│       │   ├── LobbyNPC.gd
│       │   ├── LobbyPortal.gd
│       │   ├── LobbyPlayerReplica.gd
│       │   ├── LobbyPresenceManager.gd ← Autoload
│       │   ├── DayNightCycle.gd
│       │   └── CloudSystem.gd
│       ├── matchmaking/
│       │   └── MatchmakingScreen.gd
│       ├── networking/
│       │   ├── NetworkClock.gd      ← Autoload
│       │   ├── InputSerializer.gd
│       │   ├── SnapshotBuffer.gd
│       │   ├── ClientPrediction.gd
│       │   ├── ServerReconciliation.gd
│       │   ├── PlayerReplica.gd
│       │   ├── NetworkSyncManager.gd ← Autoload
│       │   ├── RoomManager.gd       ← Autoload
│       │   ├── NetworkedSpawner.gd  ← Autoload
│       │   └── GameSession.gd       ← Autoload
│       ├── optimization/
│       │   ├── ObjectPoolBase.gd
│       │   ├── SceneOptimizer.gd
│       │   └── PerformanceMonitor.gd ← F3 debug overlay
│       ├── progression/
│       │   ├── ProgressionManager.gd ← Autoload
│       │   └── MatchResultScreen.gd
│       ├── ui/
│       │   ├── UIManager.gd         ← Autoload (CanvasLayer 10)
│       │   ├── GlassPanel.gd
│       │   ├── AnimatedButton.gd
│       │   ├── LobbyHUD.gd
│       │   ├── MovementHUD.gd
│       │   ├── WeaponHUD.gd
│       │   ├── DamageNumber.gd
│       │   ├── DamageNumberPool.gd  ← Autoload
│       │   └── screens/
│       │       └── [11 screen scripts]
│       ├── utilities/
│       │   ├── LumoraConstants.gd   ← All enums/constants
│       │   └── MathUtils.gd         ← spring_damp_v2, lerp helpers
│       ├── weapons/
│       │   ├── WeaponBase.gd
│       │   ├── WeaponSlot.gd
│       │   └── [8 weapon scripts: EnergyRifle, ArcBow, PhotonBlade,
│       │          GravityCannon, WindLauncher, IceBlaster,
│       │          FlameCannon, VoidSpear]
│       └── world/
│           ├── BouncePad.gd
│           └── MovingPlatform.gd
│
├── server/                          ← Node.js backend
│   ├── Dockerfile
│   ├── .env.example
│   ├── package.json
│   └── src/
│       ├── index.js                 ← Bootstrap
│       ├── app.js                   ← Express middleware + routes
│       ├── ai/
│       │   ├── aiService.js         ← Job queue, Replicate/ComfyUI/mock
│       │   ├── aiController.js
│       │   └── aiRoutes.js
│       ├── auth/
│       │   ├── authController.js
│       │   └── authRoutes.js
│       ├── customization/
│       │   ├── customizationController.js
│       │   └── customizationRoutes.js
│       ├── database/
│       │   ├── connection.js
│       │   └── models/Player.js
│       ├── game/
│       │   ├── socketServer.js      ← Socket.IO + presence + game handlers
│       │   ├── gameSessionHandler.js
│       │   ├── lagCompensator.js
│       │   └── inputValidator.js
│       ├── lobby/
│       │   ├── lobbyService.js
│       │   ├── lobbyController.js
│       │   └── lobbyRoutes.js
│       ├── matchmaking/
│       │   ├── matchmakingService.js ← ELO tier buckets, auto-expand
│       │   ├── matchmakingController.js
│       │   └── matchmakingRoutes.js
│       ├── middleware/
│       │   ├── authGuard.js
│       │   ├── errorHandler.js
│       │   └── notFound.js
│       ├── progression/
│       │   ├── progressionController.js
│       │   └── progressionRoutes.js
│       ├── social/
│       │   ├── friendsService.js    ← Friends CRUD + online cache
│       │   ├── socialRoutes.js
│       │   └── presenceHandler.js   ← WS presence broadcasting
│       └── utils/
│           ├── constants.js
│           └── logger.js
│
├── infra/
│   └── nginx/
│       └── nginx.conf
│
├── docs/
│   ├── PHASE_1_COMPLETE.md
│   ├── PHASE_2_COMPLETE.md
│   ├── PHASE_3_COMPLETE.md
│   ├── PHASE_4_COMPLETE.md
│   ├── PHASE_5_COMPLETE.md
│   └── LUMORA_COMPLETE.md          ← This file
│
├── docker-compose.yml
├── .github/workflows/deploy.yml    ← CI/CD pipeline
└── .gitignore
```

---

## 3. Autoload Singletons

All 18 autoloads registered in `project.godot`:

| Name | Path | Purpose |
|------|------|---------|
| `GameManager` | `autoloads/GameManager.gd` | Global state machine |
| `NetworkManager` | `autoloads/NetworkManager.gd` | ENet + WebSocket client |
| `AudioManager` | `autoloads/AudioManager.gd` | Music + SFX buses |
| `SceneManager` | `autoloads/SceneManager.gd` | Scene transitions |
| `PlayerData` | `autoloads/PlayerData.gd` | Local player profile cache |
| `EventBus` | `autoloads/EventBus.gd` | Global signal relay |
| `SettingsManager` | `autoloads/SettingsManager.gd` | Graphics/audio/accessibility |
| `ProjectilePool` | `combat/ProjectilePool.gd` | Phase 3 object pool |
| `DamageNumberPool` | `ui/DamageNumberPool.gd` | Phase 3 object pool |
| `HitEffectPool` | `combat/HitEffectPool.gd` | Phase 3 object pool |
| `NetworkClock` | `networking/NetworkClock.gd` | Server time sync |
| `NetworkSyncManager` | `networking/NetworkSyncManager.gd` | Input + snapshot sync |
| `RoomManager` | `networking/RoomManager.gd` | Room create/join/leave |
| `NetworkedSpawner` | `networking/NetworkedSpawner.gd` | Player spawning |
| `GameSession` | `networking/GameSession.gd` | In-match state |
| `UIManager` | `scenes/ui/UIManager.tscn` | Screen stack |
| `LobbyPresenceManager` | `lobby/LobbyPresenceManager.gd` | Real-time presence |
| `AvatarGenerator` | `ai/AvatarGenerator.gd` | AI avatar pipeline |
| `AICoach` | `ai/AICoach.gd` | Post-match coaching |
| `CosmeticDatabase` | `customization/CosmeticDatabase.gd` | Item registry |
| `ProgressionManager` | `progression/ProgressionManager.gd` | XP/Rank/BP |

---

## 4. Phase Completion Summary

| Phase | Title | Status | Key Deliverables |
|-------|-------|--------|-----------------|
| 1 | Project Setup | ✅ | Godot project, Node.js server, Docker, CI/CD scaffold |
| 2 | Character Controller | ✅ | Walk, Sprint, Jump×2, Wall Jump/Slide, Air/Ground Dash, Jetpack, Grapple, Bounce Pads, Moving Platforms, LumoraCamera |
| 3 | Weapons & Combat | ✅ | 8 weapons with primary/secondary/ultimate, 7 status effects, projectile pool, damage numbers |
| 4 | Online Multiplayer | ✅ | Client prediction, server reconciliation, ENet + WS, room codes, lag compensation |
| 5 | Lobby System | ✅ | Sky island lobby, 11 UI screens, presence system, social (friends/party/chat) |
| 6 | AI Avatar Generator | ✅ | Selfie upload → feature detection → Stable Diffusion → anime avatar; Replicate + ComfyUI + mock providers |
| 7 | Customization | ✅ | 30+ cosmetic items, CharacterCustomizer, EmoteSystem wheel, shop, inventory, loadout save |
| 8 | Matchmaking | ✅ | ELO tier buckets, expand over time, 8 modes, match found flow |
| 9 | Ranking & Progression | ✅ | XP/level, rank points 7 tiers, battle pass 50 tiers, match result screen, leaderboard |
| 10 | Optimization & Deployment | ✅ | ObjectPool, SceneOptimizer, PerformanceMonitor, Nginx, Dockerfile, docker-compose, GitHub Actions |

---

## 5. Deployment Instructions

### Prerequisites
- Docker + Docker Compose
- A domain name (e.g. playlumora.com)
- MongoDB Atlas connection string
- SSL certificate (Let's Encrypt recommended)

### Quick Start — Local Development

```bash
# 1. Clone repository
git clone https://github.com/yourname/lumora.git && cd lumora

# 2. Configure server environment
cp server/.env.example server/.env
# Edit server/.env with your values

# 3. Start all services
docker compose up -d

# 4. Server runs at http://localhost:3000
# 5. Open Godot, import client/project.godot, and hit Play

# Check server health
curl http://localhost:3000/health
```

### Production Deployment

```bash
# 1. Point DNS A record to your VPS IP

# 2. SSH into VPS
ssh user@your-vps-ip

# 3. Install Docker
curl -fsSL https://get.docker.com | sh

# 4. Clone repo
git clone https://github.com/yourname/lumora.git /opt/lumora && cd /opt/lumora

# 5. Set environment variables
cp server/.env.example server/.env
nano server/.env  # Fill in production values

# 6. Get SSL certificates (Let's Encrypt)
certbot certonly --standalone -d playlumora.com
cp /etc/letsencrypt/live/playlumora.com/fullchain.pem infra/nginx/certs/
cp /etc/letsencrypt/live/playlumora.com/privkey.pem   infra/nginx/certs/

# 7. Build and start
docker compose up -d --build

# 8. Export Godot web build
# In Godot: Project > Export > Web (HTML5)
# Output to: lumora/web-export/
# Nginx serves this at https://playlumora.com/

# 9. Set GitHub Actions secrets for automated deploys:
#    DEPLOY_HOST, DEPLOY_USER, DEPLOY_SSH_KEY
```

### Steam Export (Windows/Linux)

```bash
# In Godot Editor:
# Project > Export > Windows Desktop (or Linux)
# Enable "Embed PCK" for single-file distribution
# Include required shaders + assets
```

---

## 6. Environment Variables

See `server/.env.example` for full documentation.

**Critical variables (must be set for production):**

| Variable | Description |
|----------|-------------|
| `MONGODB_URI` | MongoDB Atlas connection string |
| `JWT_SECRET` | Min 32-char random secret |
| `CLIENT_ORIGIN` | Your game domain (CORS) |
| `AI_PROVIDER` | `mock` / `replicate` / `comfyui` |
| `REPLICATE_API_TOKEN` | Only if `AI_PROVIDER=replicate` |

---

## 7. Placeholder Assets

The following assets must be created/sourced before a public release. All code references are ready; only the files are missing:

### 🎵 Audio (Required)
| File | Type | Description |
|------|------|-------------|
| `assets/audio/music/music_lobby.ogg` | Music | Chill anime lobby BGM, looping ~3 min |
| `assets/audio/music/music_battle_*.ogg` | Music | 3 battle tracks per map theme |
| `assets/audio/music/music_result.ogg` | Music | Victory/defeat jingle |
| `assets/audio/sfx/sfx_btn_hover.ogg` | SFX | Subtle UI hover tone |
| `assets/audio/sfx/sfx_btn_click.ogg` | SFX | UI button click |
| `assets/audio/sfx/sfx_portal_enter.ogg` | SFX | Portal activation chime |
| `assets/audio/sfx/sfx_npc_interact.ogg` | SFX | NPC interaction ding |
| `assets/audio/sfx/sfx_match_found.ogg` | SFX | Match found fanfare |
| `assets/audio/sfx/sfx_level_up.ogg` | SFX | Level up chime |
| `assets/audio/sfx/sfx_rank_up.ogg` | SFX | Rank up fanfare |
| `assets/audio/sfx/sfx_weapon_*.ogg` | SFX | One fire sound per weapon (×8) |
| `assets/audio/sfx/sfx_jump.ogg` | SFX | Jump sound |
| `assets/audio/sfx/sfx_land.ogg` | SFX | Landing sound |
| `assets/audio/sfx/sfx_dash.ogg` | SFX | Dash sound |

### 🎨 Textures / Art (Required)
| File | Description |
|------|-------------|
| `assets/textures/characters/player_spritesheet.png` | Player body (all animations) |
| `assets/textures/characters/npc_*.png` | NPC sprites (4 NPCs) |
| `assets/textures/maps/sky_temple_*.png` | Sky Temple map tiles |
| `assets/textures/maps/floating_castle_*.png` | Floating Castle tiles |
| `assets/textures/ui/icon.png` | Game icon (1024×1024) |
| `assets/textures/ui/logo.png` | LUMORA logo |
| `assets/textures/effects/hit_effect.png` | Hit flash VFX sprite |
| `assets/textures/effects/portal_ring.png` | Portal ring sprite |

### 🎬 Animations (Required — AnimationPlayer tracks)
| Scene | Animations Needed |
|-------|------------------|
| `LobbyPlayer.tscn` | `idle`, `run`, `sprint`, `jump`, `fall`, `landing`, `emote_wave`, `emote_dance`, `emote_heart` |
| `Player.tscn` | All above + weapon hold poses for each of 8 weapons |
| `LobbyNPC.tscn` | `idle`, `emote_wave` |
| `LobbyPortal.tscn` | `portal_spin` |

### 🗺️ Maps (Required — Scene geometry)
All 10 maps need full collision geometry, decoration placement, and parallax layers. Currently only `TestLevel.tscn` and `MultiplayerTest.tscn` exist.

---

## 8. API Reference

### Authentication
| Method | Endpoint | Description |
|--------|----------|-------------|
| POST | `/api/auth/register` | Email registration |
| POST | `/api/auth/login` | Email login |
| POST | `/api/auth/google` | Google OAuth |
| POST | `/api/auth/discord` | Discord OAuth |
| POST | `/api/auth/refresh` | Refresh JWT |

### Progression
| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/api/progression/profile` | Get player profile |
| POST | `/api/progression/match-end` | Record match result |
| PATCH | `/api/progression/display-name` | Update display name |
| GET | `/api/progression/leaderboard` | Get leaderboard |
| POST | `/api/progression/battle-pass/activate` | Buy premium pass |

### Customization
| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/api/customization/inventory` | Get owned items |
| GET | `/api/customization/catalogue` | Get shop catalogue |
| POST | `/api/customization/purchase` | Buy item |
| POST | `/api/customization/equip` | Equip cosmetic |
| POST | `/api/customization/loadout` | Save full loadout |
| POST | `/api/customization/avatar` | Update avatar data |

### AI
| Method | Endpoint | Description |
|--------|----------|-------------|
| POST | `/api/ai/avatar/generate` | Upload selfie → generate avatar |
| GET | `/api/ai/avatar/status/:jobId` | Poll generation job |
| POST | `/api/ai/avatar/detect-features` | Feature detection only |
| POST | `/api/ai/wallpaper/generate` | Generate wallpaper |

### Social
| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/api/social/friends` | Friend list |
| POST | `/api/social/friends/request` | Send friend request |
| POST | `/api/social/friends/respond` | Accept/decline |
| DELETE | `/api/social/friends/:id` | Unfriend |
| GET | `/api/social/search?q=` | Search players |
| GET | `/api/social/online-count` | Lobby online count |

### Matchmaking
| Method | Endpoint | Description |
|--------|----------|-------------|
| POST | `/api/matchmaking/join` | Join queue |
| POST | `/api/matchmaking/leave` | Leave queue |
| GET | `/api/matchmaking/status` | Queue status |

---

## 9. Git Commit Messages

```
feat(phase1): project setup — Godot 4, Node.js server, Docker, CI/CD scaffold
feat(phase2): character controller — walk/sprint/jump×2/wall-jump/dash/jetpack/grapple
feat(phase3): weapons & combat — 8 weapons, 7 status effects, projectile pool
feat(phase4): online multiplayer — client prediction, ENet, room codes, lag compensation
feat(phase5): lobby system — sky island, 11 UI screens, presence, social
feat(phase6): AI avatar generator — selfie→anime pipeline, Replicate/ComfyUI/mock
feat(phase7): customization system — 30+ cosmetics, emote wheel, shop, loadout
feat(phase8): matchmaking — ELO tier buckets, auto-expand, 8 modes
feat(phase9): ranking & progression — XP/level, rank tiers, battle pass, leaderboard
feat(phase10): optimization & deployment — object pools, nginx, Docker, CI/CD complete
release(v1.0.0): LUMORA production release — all 10 phases complete
```

---

*LUMORA © 2024 — Create Your Legend. Battle Beyond the Sky.*
