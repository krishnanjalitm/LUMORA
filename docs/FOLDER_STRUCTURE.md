lumora/
├── README.md
├── docker-compose.yml
│
├── .github/
│   └── workflows/
│       └── ci.yml                          ← GitHub Actions CI/CD
│
├── docs/
│   └── PHASE_1_COMPLETE.md
│
├── client/                                  ← Godot 4 Project
│   ├── project.godot                        ← Engine config, autoloads, input map
│   │
│   ├── assets/
│   │   ├── fonts/                           ← Custom anime-style fonts (TTF/OTF)
│   │   ├── shaders/
│   │   │   ├── LumoraCelShader.gdshader     ← Anime cel shading (2 shadow bands + rim)
│   │   │   ├── LumoraOutlineShader.gdshader ← Animated character outline
│   │   │   └── LumoraBloomShader.gdshader   ← Screen-space bloom / glow
│   │   ├── textures/
│   │   │   ├── characters/                  ← Sprite sheets, avatar part layers
│   │   │   ├── effects/                     ← Particle textures, VFX sheets
│   │   │   ├── maps/                        ← Tile sets, map backgrounds
│   │   │   ├── pets/                        ← Pet sprite sheets
│   │   │   ├── ui/                          ← UI panels, icons, buttons
│   │   │   └── weapons/                     ← Weapon sprites
│   │   └── audio/
│   │       ├── music/                       ← .ogg BGM tracks (12 tracks defined)
│   │       └── sfx/                         ← .ogg / .wav sound effects
│   │
│   ├── scenes/
│   │   ├── characters/                      ← Player.tscn, Bot.tscn (Phase 2)
│   │   ├── effects/                         ← Particle systems (Phase 2+)
│   │   ├── game/                            ← GameSession.tscn (Phase 4)
│   │   ├── lobby/                           ← Lobby.tscn (Phase 5)
│   │   ├── maps/                            ← 10 arena maps (Phase 2+)
│   │   ├── ui/                              ← MainMenu.tscn, HUD.tscn, etc.
│   │   └── weapons/                         ← 8 weapon scenes (Phase 3)
│   │
│   └── scripts/
│       ├── autoloads/
│       │   ├── GameManager.gd               ← Global state machine (Boot→Menu→Lobby→Game)
│       │   ├── EventBus.gd                  ← Decoupled signal relay (70+ signals)
│       │   ├── NetworkManager.gd            ← ENet + WebSocket client, reconnect logic
│       │   ├── AudioManager.gd              ← Music crossfade, SFX pool (32 players)
│       │   ├── SceneManager.gd              ← Animated scene transitions
│       │   ├── PlayerData.gd                ← Local profile cache, XP, cosmetics
│       │   └── SettingsManager.gd           ← Graphics/audio/control settings
│       ├── utilities/
│       │   ├── LumoraConstants.gd           ← All game constants & enums
│       │   └── MathUtils.gd                 ← Math helpers, spring-damper, time format
│       ├── characters/                      ← Phase 2
│       ├── weapons/                         ← Phase 3
│       ├── abilities/                       ← Phase 3
│       ├── animations/                      ← Phase 2
│       ├── networking/                      ← Phase 4
│       ├── ui/                              ← Phase 2 (Main Menu UI)
│       ├── maps/                            ← Phase 2
│       ├── audio/                           ← Phase 2
│       ├── effects/                         ← Phase 2
│       ├── ai/                              ← Phase 6
│       ├── progression/                     ← Phase 9
│       └── customization/                   ← Phase 7
│
└── server/                                  ← Node.js Backend
    ├── package.json
    ├── Dockerfile                           ← Multi-stage Alpine image
    ├── .env.example
    └── src/
        ├── index.js                         ← Entry point — HTTP + Socket.IO + MongoDB
        ├── app.js                           ← Express app (middleware + route mounting)
        ├── auth/
        │   ├── authController.js            ← register, login, refresh, logout, OAuth
        │   └── authRoutes.js                ← /api/auth/* with rate limiting
        ├── matchmaking/
        │   ├── matchmakingService.js        ← ELO queue, bracket expansion, ELO calc
        │   ├── matchmakingController.js
        │   └── matchmakingRoutes.js         ← /api/matchmaking/*
        ├── lobby/
        │   ├── lobbyService.js              ← In-memory lobbies, code generation
        │   ├── lobbyController.js
        │   └── lobbyRoutes.js               ← /api/lobby/*
        ├── game/
        │   └── socketServer.js              ← Socket.IO: lobby chat, matchmaking WS
        ├── progression/
        │   ├── progressionController.js     ← XP, leaderboard, battle pass, missions
        │   └── progressionRoutes.js         ← /api/progression/*
        ├── customization/
        │   ├── customizationController.js   ← Inventory, shop, equip, avatar patch
        │   └── customizationRoutes.js       ← /api/customization/*
        ├── ai/
        │   ├── aiController.js              ← Avatar gen proxy (Phase 6 full pipeline)
        │   └── aiRoutes.js                  ← /api/ai/*
        ├── database/
        │   ├── connection.js                ← MongoDB Atlas with retry
        │   └── models/
        │       └── Player.js                ← Full player schema (avatar, cosmetics, stats)
        ├── middleware/
        │   ├── authGuard.js                 ← JWT verification, req.player injection
        │   ├── errorHandler.js              ← Global error handler
        │   └── notFound.js                  ← 404 handler
        └── utils/
            └── logger.js                    ← Winston (console + rotating file)
