# LUMORA
### *"Create Your Legend. Battle Beyond the Sky."*

LUMORA is a premium, free-to-play, anime-inspired 2D multiplayer platform arena action game. The project features a Godot 4 client and a high-performance Node.js / Socket.IO backend. Players customize elementally-charged anime guardians, generate personalized avatars from selfies using AI, and compete in fast-paced, server-authoritative matches across beautiful floating sky worlds.

---

## Table of Contents
1. [Game Overview](#game-overview)
2. [Key Features](#key-features)
3. [Technology Stack](#technology-stack)
4. [System Architecture](#system-architecture)
   - [Client Architecture (Godot 4)](#client-architecture-godot-4)
   - [Server Architecture (Node.js)](#server-architecture-nodejs)
   - [Real-time Networking Pipeline](#real-time-networking-pipeline)
   - [Lag Compensation](#lag-compensation)
5. [Project Structure](#project-structure)
6. [Getting Started](#getting-started)
   - [Prerequisites](#prerequisites)
   - [Backend Configuration](#backend-configuration)
   - [Running the Backend Locally](#running-the-backend-locally)
   - [Running the Client Locally](#running-the-client-locally)
   - [Running with Docker Compose](#running-with-docker-compose)
7. [Testing & Quality Assurance](#testing--quality-assurance)
8. [License](#license)

---

## Game Overview

| Category | Specifications |
| :--- | :--- |
| **Genre** | 2D Multiplayer Platform Arena Action |
| **Client Engine** | Godot 4.x (GDScript) |
| **Backend Engine** | Node.js (Express, Socket.IO) + Dedicated ENet Server |
| **Theme** | Anime Fantasy + Sci-Fi |
| **Target Platforms** | Desktop Web, Windows, Linux, Steam |
| **Business Model** | Free-to-Play, Cosmetics Only (Zero Pay-to-Win mechanics) |
| **Match Format** | 5–10 minute fast-paced matches (up to 8 players) |

### The Lore of Lumora
Thousands of years ago, the Sky Realms were powered by mysterious energy crystals called **Lumina Cores**. Following the catastrophic event known as **"The Great Fracture,"** the floating civilizations were torn apart. 

Today, elite warriors called **Lumora Guardians** traverse the skies using ancient **Sky Gates**. Every Guardian carries an **Aether Core** capable of reshaping ambient energy into elemental weapons. You are one of these Guardians. Customize your abilities, wield powerful elements, and conquer the sky arenas!

---

## Key Features

- **AI Selfie-to-Anime Avatar Generator**: Integrates OpenCV + Stable Diffusion (via Replicate API or self-hosted ComfyUI) to convert a selfie into a custom anime-style sprite sheet.
- **Dynamic Physics-Based Movement**: High-fidelity platformer controller featuring coyote time, wall-jumping, dash mechanics, and gravity modifications.
- **Robust Elemental Combat**: Features 8 unique weapons representing 6 elements (Fire, Ice, Light, Shadow, Wind, Lightning):
  - ⚡ **Energy Rifle (Lightning)**: Rapid-fire shots, 3-round bursts, and piercing stun beams.
  - 🏹 **Arc Bow (Wind)**: Gravity-affected arrows, tracking shots, and slow-inflicting volleys.
  - ✦ **Photon Blade (Light Melee)**: 3-hit combos with knockback, blind teleports, and 360-degree AoE.
  - 🌀 **Gravity Cannon (Shadow)**: Explosive gravity orbs and pull-in singularities.
  - 💨 **Wind Launcher (Wind)**: Bouncing projectiles, wind pushes, and flight-enabling storms.
  - ❄️ **Ice Blaster (Ice)**: Slowing shards, solid ice walls, and screen-wide freeze blizzards.
  - 🔥 **Flame Cannon (Fire)**: Hitscan fire arcs, explosive molten shots, and defensive firewalls.
  - 🌑 **Void Spear (Shadow)**: Piercing lances, wall-ricocheting throws, and high-damage rapid-fire eclipse mode.
- **Real-Time Client-Side Prediction**: Local gameplay feels responsive and lag-free, immediately registering movements and actions before the server confirms them.
- **Drift-Correcting Network Clock**: A synchronized 60 Hz clock keeping client and server ticks closely aligned (within $\pm 1$ tick tolerance).
- **Authoritative Server Architecture**: Built-in anti-cheat and movement sanitization. The server retains authority over the game state, reconciling clients on position discrepancies.
- **Dynamic Lobby & Matchmaking**: 6-character room codes for custom matches, combined with Socket.IO matchmaking queues and Elo rankings.

---

## Technology Stack

- **Frontend & Client**: [Godot Engine 4.x](https://godotengine.org/) (utilizing GDScript, GLSL Shaders, GPUParticles2D, and ENet).
- **Backend Core**: Node.js + Express (REST API endpoints for authentication, profile management, and progression).
- **WebSockets**: Socket.IO (room management, matchmaking queues, chat, and server brokering).
- **Primary Database**: MongoDB Atlas (persisting profiles, inventories, progression, match history, and Elo).
- **Cache & Session Store**: Redis (managing matchmaking queues and hot player sessions).
- **AI Avatar Generation**: Python FastAPI + Stable Diffusion (deployed via Replicate serverless endpoints or ComfyUI).
- **Containerization & Hosting**: Docker, Docker Compose, and Nginx (reverse-proxy setup with SSL certificates).
- **CI/CD**: GitHub Actions workflows for continuous integration (linting, Jest testing) and deployment.

---

## System Architecture

### Client Architecture (Godot 4)
The Godot client uses a modular autoload design to handle global states, asset caching, and networking operations:

```
Autoload Singletons
├── GameManager        - Main game loop and local state machine
├── NetworkSyncManager - Establishes 3-channel ENet communication
├── RoomManager        - Interfaces with the Socket.IO HTTP/WS backend
├── NetworkClock       - 60 Hz synchronized network clock
├── EventBus           - Decoupled signal router for combat, UI, and networking
├── AudioManager       - SFX and dynamic music management
└── SettingsManager    - Persists settings (audio, graphics, controls)

Game Loop
├── GameSession        - Server-authoritative physics simulation (runs on host/server)
├── PlayerController   - Local character controller capturing inputs
├── WeaponSlot         - Weapon switching and cooling manager
└── UIManager          - UI canvas layers (HUD, damage numbers, overlays)
```

### Server Architecture (Node.js)
The Node.js server serves as the orchestrator, web API, and authoritative state coordinator:

```
Express App
├── /auth              - Registration, login, and JWT token issuance
├── /matchmaking       - Queue management and matchmaking pools
├── /lobby             - CRUD API for game rooms
├── /customization     - Shop and custom avatar endpoints
└── /progression       - XP, levels, and battle pass rewards

WebSocket Namespaces
├── /lobby             - Real-time lobby state, player ready triggers
└── /game              - Autoritative session orchestration
```

### Real-Time Networking Pipeline
Lumora implements a multi-channel networking structure over ENet:

```
CLIENT (Godot 4 ENet)
  PlayerController ──> ClientPrediction ──> InputSerializer
        ▲                      │ 17-byte binary frames @ 20 Hz
        │                      ▼
        │              NetworkSyncManager.send_input()
        │                      │ ENet Channel 0 (unreliable_ordered)
        │                      ▼
  ServerReconciliation <── SnapshotBuffer <── WorldState bytes (60 Hz)
        │                                        ENet Channel 2
        ▼
  PlayerReplica (Other Players) <── Interpolate / Extrapolate
```

1. **Input Serialization**: The client captures inputs (including direction, dash, aim coordinates, and active action flags) and packs them into a compact **17-byte binary frame**.
2. **Channel Distribution**:
   - **Channel 0 (Unreliable Ordered)**: Client inputs are broadcasted at 20 Hz. To mitigate packet loss, each packet contains redundant data for the last 3 input frames (tolerating up to 66% packet loss).
   - **Channel 1 (Reliable)**: Rare state changes (spawns, deaths, lobby starts) use reliable ordering.
   - **Channel 2 (Unreliable Ordered)**: Server broadcasts world snapshots to all players at 60 Hz (26 bytes per player).
3. **Reconciliation Thresholds**:
   - **< 3 pixels**: Corrected smoothly via a correction velocity vector (no visual teleportation).
   - **3 to 80 pixels**: Velocity correction scaled with a 40% LERP factor.
   - **> 80 pixels**: Severe packet loss or desync. The client forces a hard snap and re-simulates physics from the error tick.

### Lag Compensation
To ensure fair combat for players with latency, the server maintains a 64-tick (approx. 1.07s) circular buffer of player collision boxes (`lagCompensator.js`). 
- When a hitscan attack or projectile impact is reported, the server backtracks the target's hitbox to the precise tick the attacker fired.
- The server performs a **Liang-Barsky line-segment ↔ AABB intersection test** to validate hits.
- Rewind is capped at **30 ticks (500ms)** to prevent exploiters from triggering hits from extreme lag.

---

## Project Structure

```
lumora/
├── .github/workflows/          # GitHub Actions workflows (CI/CD)
│   ├── ci.yml                  # Code styling check and Jest test runner
│   └── deploy.yml              # Automated deploy configuration
├── client/                     # Godot 4 Game Project
│   ├── project.godot           # Godot project settings
│   ├── assets/                 # Fonts, SFX, shaders, and UI textures
│   ├── scenes/                 # Game scenes (Lobby, Arena maps, custom UI)
│   └── scripts/
│       ├── autoloads/          # Singletons (NetworkClock, EventBus, etc.)
│       ├── combat/             # Health, status effects, projectiles
│       ├── customization/      # Sprite sheet customization databases
│       ├── lobby/              # Presences, cloud system, portals
│       ├── networking/         # Client prediction, reconciliation, replicators
│       └── weapons/            # Abstract WeaponBase and elemental scripts
├── server/                     # Node.js Express & WS Server
│   ├── src/
│   │   ├── app.js              # Express routing and middleware wireup
│   │   ├── index.js            # Server entrypoint
│   │   ├── auth/               # JWT authentication and social OAuth
│   │   ├── database/           # Mongoose schemas and connection setup
│   │   ├── game/               # Authoritative session, lag compensation
│   │   ├── matchmaking/        # Queue managers and matchmaking routers
│   │   └── utils/              # Winston logging and helper utilities
│   ├── tests/                  # Jest integration and unit tests
│   ├── Dockerfile              # Docker image packaging instructions
│   └── .env.example            # Environment variables template
├── docs/                       # Architecture diagrams and specifications
├── infra/                      # Nginx configurations and production scripts
└── docker-compose.yml          # Container orchestration (Node.js, Mongo, Redis, Nginx)
```

---

## Getting Started

### Prerequisites
- **Godot Engine 4.x** (Standard version)
- **Node.js** v20.0.0 or higher
- **MongoDB** (local server or Atlas cluster)
- **Redis** (local instance or managed service)
- **Docker & Docker Compose** (optional)

---

### Backend Configuration
1. Navigate to the `server` folder:
   ```bash
   cd server
   ```
2. Duplicate the `.env.example` template:
   ```bash
   cp .env.example .env
   ```
3. Open `.env` and fill in the values:
   - Provide your `MONGODB_URI` database connection string.
   - Set strong, random strings for `JWT_SECRET` and `REFRESH_TOKEN_SECRET`.
   - Configure your `REDIS_URL` (defaults to `redis://localhost:6379`).
   - If using AI avatar generation, set `AI_PROVIDER=replicate` and input your `REPLICATE_API_TOKEN`. Otherwise, leave it as `mock` for local offline testing.

---

### Running the Backend Locally
1. Install project dependencies:
   ```bash
   npm install
   ```
2. Start the development server (runs nodemon for hot-reloading):
   ```bash
   npm run dev
   ```
   The backend will bootstrap on `http://localhost:3000`.

3. To run backend integration tests:
   ```bash
   npm run test
   ```

---

### Running the Client Locally
1. Launch **Godot Engine 4.x**.
2. Click **Import** and select the `client/project.godot` file.
3. Once imported, press **F5** (or click the Play icon in the top right) to launch the default scene.

---

### Running with Docker Compose
To spin up the entire production-ready ecosystem locally (including database, cache, proxy, and app server):
1. Ensure your `.env` file in the `server` directory has been correctly populated.
2. Run from the root of the project:
   ```bash
   docker-compose up -d --build
   ```
This will compile and launch four services:
- `lumora-server`: The Node.js application hosting REST APIs and Socket.IO.
- `lumora-mongo`: A MongoDB instance persisting game data.
- `lumora-redis`: Redis cache handling matchmaking states and session stores.
- `lumora-nginx`: Reverse proxy serving static content and routing API/WS endpoints.

---

## Testing & Quality Assurance

LUMORA comes with a dedicated multiplayer testing environment to validate real-time synchronization under simulated network conditions.

### Running a Local Multiplayer Test
1. Start your local server: `cd server && npm run dev`.
2. Open the Godot project in **two separate instances** (either by opening two Godot editors or launching a standalone export).
3. Open the scene `scenes/levels/MultiplayerTest.tscn` in the editor.
4. **Instance 1 (Host)**:
   - Launch the scene.
   - Press **H** to host the match.
   - Copy the 6-character room code printed in the debugger console.
5. **Instance 2 (Guest)**:
   - Provide the room code via environment variable or in the UI.
   - Press **J** to join the room.
6. **Start Match**:
   - Both clients press **R** to mark themselves as ready.
   - ENet channels will automatically connect, initiating prediction and reconciliation loops.

### Simulating Lag (Linux / MacOS)
To test reconciliation behavior under high packet loss or latency, run the following network simulation command on your loopback interface:
```bash
sudo tc qdisc add dev lo root netem delay 50ms 10ms
```
This adds 50ms (with 10ms jitter) of latency to local loopback traffic, allowing you to monitor how the client smoothly interpolates replicas and reconciles prediction mismatches.

---

## License

This project is licensed under the MIT License. See the [LICENSE](LICENSE) file for details.

LUMORA © 2026. All rights reserved. Made by the Lumora Guardians community.
