# LUMORA — Phase 5 Complete: Lobby System

## Overview

Phase 5 transforms LUMORA from a raw multiplayer tech demo into a living, breathable game world. The lobby is no longer a static menu — it is an **interactive floating sky island** where your anime avatar physically walks around, meets other online players, and steps through glowing portals to access every corner of the game.

---

## What Was Built

### 🌍 Lobby World

| File | Purpose |
|------|---------|
| `client/scripts/lobby/LobbyWorld.gd` | Sky island environment controller — spawns player, NPCs, portals, manages day/night/clouds |
| `client/scripts/lobby/LobbyPlayer.gd` | Fully playable avatar: walk, run, jump, interact (E key), 10 emote hotkeys |
| `client/scripts/lobby/LobbyNPC.gd` | 4 named NPCs (Lyra the shopkeeper, Kael the quest giver, Sera the trainer, Vex the archivist) |
| `client/scripts/lobby/LobbyPortal.gd` | Glowing animated portals with pulse tween, colour per destination |
| `client/scripts/lobby/LobbyPlayerReplica.gd` | Interpolated replicas of other online players visible in the world |
| `client/scripts/lobby/DayNightCycle.gd` | 7-phase 24h cycle: midnight → dawn → morning → noon → afternoon → dusk → night |
| `client/scripts/lobby/CloudSystem.gd` | 3-layer parallax cloud system + 60-cherry-blossom petal particle pool |
| `client/scripts/lobby/LobbyPresenceManager.gd` | Real-time presence sync via WebSocket (enter/leave/move/emote) — autoload |
| `client/scenes/lobby/LobbyWorld.tscn` | Lobby world scene with island ground, platforms, parallax sky, camera |
| `client/scenes/lobby/LobbyPlayer.tscn` | Player scene with capsule collision, visuals, animation player, emote bubble |
| `client/scenes/lobby/LobbyNPC.tscn` | NPC scene with aura particles, name/hint labels |
| `client/scenes/lobby/LobbyPortal.tscn` | Portal scene with ring geometry, particles, animated pulse |
| `client/scenes/lobby/LobbyPlayerReplica.tscn` | Other-player replica scene |

---

### 🖥️ UI System

| File | Purpose |
|------|---------|
| `client/scripts/ui/UIManager.gd` | Screen stack with animated slide push/pop — autoload |
| `client/scripts/ui/GlassPanel.gd` | Reusable glassmorphism panel (dark glass + accent border) |
| `client/scripts/ui/AnimatedButton.gd` | Scale bounce + hover glow + audio feedback button |
| `client/scripts/ui/LobbyHUD.gd` | Always-visible overlay: currency, online count, quick bar, notification toasts |
| `client/scenes/ui/UIManager.tscn` | UIManager scene node (CanvasLayer 10, dim rect, toast) |

---

### 📱 Screen Library (11 Screens)

| Screen | Path | Features |
|--------|------|---------|
| **Room Browser** | `RoomBrowserScreen` | Browse public rooms, join by code, create room with mode/map/privacy, quick match |
| **Friends** | `FriendsScreen` | Online/All/Requests/Find tabs, invite to party, DM, accept/decline requests |
| **Profile** | `ProfileScreen` | Avatar preview, edit display name, stats grid (K/D/wins/playtime/fav weapon), XP bar |
| **Inventory** | `InventoryScreen` | 10-category grid, rarity borders, equip/unequip, equipped indicator |
| **Shop** | `ShopScreen` | Featured cards, full catalogue, coin/crystal display, buy flow, rarity colours |
| **Battle Pass** | `BattlePassScreen` | 50-tier reward track, XP progress bar, free vs premium rewards, buy premium |
| **Achievements** | `AchievementsScreen` | Achievements tab, Daily/Weekly/Season mission tabs with progress bars |
| **Leaderboard** | `LeaderboardScreen` | Global/Season/Friends tabs, medals, score formatting, own-rank highlight strip |
| **Settings** | `SettingsScreen` | Audio sliders (realtime), graphics quality/vsync/FPS/motion/particles, language, logout |
| **Party** | `PartyScreen` | Party member slots, ready toggle, host start button, party chat, leave |
| **Global Chat** | `GlobalChatScreen` | Global/Region/DM channels, emoji panel, rate-limited send, message history |

All screens use `UIManager.push("screen_id")` / `UIManager.pop()` with a slide animation.

---

### 🌐 Server — Social Module

| File | Purpose |
|------|---------|
| `server/src/social/friendsService.js` | MongoDB friend CRUD: add, respond, unfriend, search |
| `server/src/social/socialRoutes.js` | REST API: `GET /api/social/friends`, `POST /api/social/friends/request`, etc. |
| `server/src/social/presenceHandler.js` | WebSocket presence: enter/leave/move/emote/heartbeat, lobby count |

`presenceHandler` is registered in `socketServer.js` for every authenticated connection. `socialRoutes` is mounted in `app.js`.

---

## Architecture Highlights

```
LobbyWorld.tscn (main scene)
├── DayNightCycle     — sky colour, ambient, weather phases
├── CloudSystem       — 3-layer clouds + cherry blossom petals
├── ParallaxBackground — infinite sky mountains
├── IslandGround      — static collision + polygon mesh art
├── PlatformA/B       — floating side platforms
├── NPCs/             — 4 named NPCs
├── Portals/          — 4 glowing portal entry points
├── Replicas/         — online player replicas (spawned at runtime)
├── LobbyPlayer       — local player avatar (spawned at runtime)
├── LumoraCamera      — spring-damper follow, lobby zoom 1.2x
└── LobbyHUD (CanvasLayer 5)
    └── UIManager     (CanvasLayer 10) — screens sit above HUD

Screen Flow:
  LobbyPortal.activated  → UIManager.push(screen_id)
  LobbyNPC.interacted    → UIManager.push(related_screen)
  LobbyHUD quick bar     → UIManager.push(settings / friends / chat / profile)
  Any screen back_btn    → UIManager.pop()
  ESC key                → UIManager.pop()
```

---

## Godot Autoloads Added

```ini
UIManager="*res://scenes/ui/UIManager.tscn"
LobbyPresenceManager="*res://scripts/lobby/LobbyPresenceManager.gd"
```

`project.godot` version bumped to `0.5.0`. Main scene set to `LobbyWorld.tscn`.

---

## New Methods Added to Existing Systems

### `PlayerData`
- `get_inventory_by_category(category)` → Array
- `is_cosmetic_equipped(item_id)` → bool
- `unequip_cosmetic(slot)`
- `clear()` — logout / data wipe

### `RoomManager`
- `create_room(config: Dictionary)` — now accepts Dictionary with mode/map/private keys
- `fetch_room_list()` — wrapper for `list_public_rooms()`
- `start_match()` — host sends start signal to server
- New signals: `room_list_updated`, `room_state_changed`, `member_joined`, `member_left`, `member_ready_changed`

### `NetworkManager`
- `disconnect_ws()` — WebSocket only disconnect (logout)

### `AudioManager`
- `set_master_volume(v)`, `set_music_volume(v)`, `set_sfx_volume(v)` — shorthand methods

### `SettingsManager`
- `save()` — shorthand for `save_settings()`
- Properties: `master_volume`, `music_volume`, `sfx_volume`, `graphics_quality`, `vsync_enabled` (aliases)

---

## Assets Required

### Art / Textures
- `assets/textures/lobby/sky_gradient.png` — 4096×1080 sky gradient (painted in engine via shader)
- `assets/textures/lobby/island_ground.png` — tileable grass/stone texture
- `assets/textures/lobby/cloud.png` — soft white cloud sprites (3 sizes)
- `assets/textures/lobby/petal.png` — cherry blossom petal sprite (64×64)
- `assets/textures/ui/glass_panel_bg.png` — subtle noise overlay for glass effect

### Animations Required (AnimationPlayer)
- `LobbyPlayer`: `idle`, `run`, `sprint`, `jump`, `fall`, `emote_wave`, `emote_dance`, `emote_heart`, `emote_gg`, `emote_thumbs_up`, `emote_laugh`
- `LobbyNPC`: `idle`, `emote_wave`
- `LobbyPortal`: `portal_spin`

### Audio Required
- `sfx_btn_hover.ogg` — subtle UI hover tone
- `sfx_btn_click.ogg` — UI button click
- `sfx_portal_enter.ogg` — portal activation chime
- `sfx_npc_interact.ogg` — NPC interaction ding
- `music_lobby.ogg` — chill anime lobby BGM (looping)

---

## Testing Plan

| Test | Expected Result |
|------|----------------|
| Launch game → `LobbyWorld.tscn` | Player spawns on island, lobby BGM plays |
| Walk left/right | Smooth movement, animation transitions |
| Press E near portal | Portal activates, UIManager slides in correct screen |
| Press E near NPC | NPC waves, correct screen opens |
| Back button / ESC | Screen slides out, returns to lobby |
| Open Settings → slide audio | AudioManager updates in real-time |
| Open Shop → click Buy | Toast notification fires |
| Open Party → Ready toggle | Button text changes, server WS sent |
| Second client connects | Replica appears in lobby world |
| Second client moves | Replica smoothly interpolates |
| Send friend request | Pending request appears in FriendsScreen > Requests tab |
| Accept friend request | Friend appears in online list |

---

## Performance Notes

- `LobbyPresenceManager` broadcasts position at 10 Hz (not per-frame)
- Cherry blossom petals use a 60-object pool (no GC churn)
- Replica interpolation uses `lerp()` at `INTERP_SPEED * delta` — smooth and framerate-independent
- Screen instances are cached after first load — no redundant instantiation
- UIManager CanvasLayer 10 sits above game world — zero render pipeline overhead

---

## Git Commit Message

```
feat(phase5): complete lobby system — animated sky island, 11 UI screens, social layer

- Interactive LobbyWorld (sky island) as game main scene
- LobbyPlayer: walk/run/jump/interact/10 emotes
- 4 NPCs with role-based auras, interaction hints, screen routing
- 4 glowing animated portals to Play/BattlePass/Inventory/Friends
- DayNightCycle (7 phases), CloudSystem (3 parallax layers + cherry blossoms)
- LobbyPlayerReplica: interpolated other-player presences
- UIManager autoload: push/pop/replace screen stack with slide animations
- GlassPanel, AnimatedButton reusable UI components
- LobbyHUD: currency, online count, quick bar, notification toasts
- 11 screen scripts: RoomBrowser, Friends, Profile, Inventory, Shop,
  BattlePass, Achievements, Leaderboard, Settings, Party, GlobalChat
- All 11 screen .tscn files + lobby .tscn files
- Server social module: friendsService, socialRoutes, presenceHandler
- presenceHandler wired into socketServer (enter/leave/move/emote/heartbeat)
- socialRoutes mounted at /api/social (friends CRUD, search, online count)
- PlayerData: get_inventory_by_category, is_cosmetic_equipped, unequip, clear
- RoomManager: create_room(Dict), fetch_room_list, start_match, 5 new signals
- NetworkManager: disconnect_ws()
- AudioManager: set_master/music/sfx_volume shorthands
- SettingsManager: save() shorthand + property aliases
- project.godot v0.5.0, UIManager + LobbyPresenceManager autoloads registered

Closes Phase 5.
```

---

## Next Phase

**Phase 6 — AI Selfie-to-Anime Avatar Generator**

- Upload a selfie → AI pipeline detects face shape, hair, eyes, skin tone
- Generate a stylized anime avatar (server-side, Stable Diffusion or similar)
- Avatar editing UI (eye shape, hair colour, skin tone sliders)
- Avatar is stored server-side and used in LobbyPlayer and battle
- Original selfie is never stored or displayed in-game
