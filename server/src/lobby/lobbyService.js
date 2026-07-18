/**
 * Lobby Service — In-Memory Lobby Management
 *
 * Creates, manages, and destroys game lobbies.
 * Emits events consumed by the Socket.IO server for real-time updates.
 */
'use strict';

const { v4: uuidv4 } = require('uuid');
const EventEmitter   = require('events');
const logger         = require('../utils/logger');

const LOBBY_MAX_IDLE_MS = 30 * 60 * 1000;   // 30 min auto-cleanup

class LobbyService extends EventEmitter {
  constructor() {
    super();
    this._lobbies = new Map();
    // Cleanup idle lobbies every 5 min
    setInterval(() => this._cleanup(), 5 * 60_000);
  }

  /**
   * Create a new lobby.
   * @param {string} hostId
   * @param {string} mode
   * @param {boolean} isPrivate
   * @returns {object} lobby
   */
  create(hostId, mode, isPrivate = false) {
    const lobbyId = uuidv4();
    const code    = this._generateCode();
    const lobby   = {
      id         : lobbyId,
      code,
      mode,
      isPrivate,
      hostId,
      players    : [{ id: hostId, isReady: false, isHost: true }],
      maxPlayers : this._maxPlayers(mode),
      state      : 'waiting',   // waiting | starting | in_game | ended
      createdAt  : Date.now(),
      updatedAt  : Date.now(),
    };
    this._lobbies.set(lobbyId, lobby);
    logger.info(`[Lobby] Created ${lobbyId} (code: ${code}, mode: ${mode})`);
    this.emit('lobby_created', lobby);
    return lobby;
  }

  /**
   * Join a lobby by code.
   */
  join(playerId, code) {
    const lobby = this._findByCode(code);
    if (!lobby) return { success: false, error: 'Lobby not found.' };
    if (lobby.state !== 'waiting') return { success: false, error: 'Match already started.' };
    if (lobby.players.length >= lobby.maxPlayers) return { success: false, error: 'Lobby is full.' };
    if (lobby.players.some((p) => p.id === playerId)) return { success: false, error: 'Already in lobby.' };

    lobby.players.push({ id: playerId, isReady: false, isHost: false });
    lobby.updatedAt = Date.now();
    this.emit('player_joined_lobby', { lobbyId: lobby.id, playerId });
    logger.info(`[Lobby] Player ${playerId} joined ${lobby.id}`);
    return { success: true, lobby };
  }

  /**
   * Remove a player from their current lobby.
   */
  leave(playerId) {
    const lobby = this._findByPlayer(playerId);
    if (!lobby) return false;

    lobby.players = lobby.players.filter((p) => p.id !== playerId);
    lobby.updatedAt = Date.now();

    // Transfer host if host left
    if (lobby.hostId === playerId && lobby.players.length > 0) {
      lobby.hostId = lobby.players[0].id;
      lobby.players[0].isHost = true;
    }

    this.emit('player_left_lobby', { lobbyId: lobby.id, playerId });

    // Destroy empty lobby
    if (lobby.players.length === 0) {
      this._lobbies.delete(lobby.id);
      this.emit('lobby_destroyed', { lobbyId: lobby.id });
    }

    return true;
  }

  setReady(playerId, lobbyId, isReady) {
    const lobby = this._lobbies.get(lobbyId);
    if (!lobby) return false;
    const player = lobby.players.find((p) => p.id === playerId);
    if (!player) return false;
    player.isReady  = isReady;
    lobby.updatedAt = Date.now();
    this.emit('lobby_updated', lobby);

    // Auto-start when all ready and lobby is full
    if (lobby.players.length === lobby.maxPlayers && lobby.players.every((p) => p.isReady)) {
      this._startMatch(lobby);
    }
    return true;
  }

  getLobby(lobbyId) {
    return this._lobbies.get(lobbyId) || null;
  }

  listPublicLobbies() {
    return Array.from(this._lobbies.values())
      .filter((l) => !l.isPrivate && l.state === 'waiting')
      .map((l) => ({ id: l.id, mode: l.mode, players: l.players.length, maxPlayers: l.maxPlayers, code: l.code }));
  }

  // ── Private ────────────────────────────────────────────────────────────────

  _generateCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    return Array.from({ length: 6 }, () => chars[Math.floor(Math.random() * chars.length)]).join('');
  }

  _maxPlayers(mode) {
    const map = { DUEL: 2, DUO: 4, TEAM: 8, FREE_FOR_ALL: 6, BOSS_RAID: 4 };
    return map[mode] || 6;
  }

  _findByCode(code) {
    for (const lobby of this._lobbies.values()) {
      if (lobby.code === code) return lobby;
    }
    return null;
  }

  _findByPlayer(playerId) {
    for (const lobby of this._lobbies.values()) {
      if (lobby.players.some((p) => p.id === playerId)) return lobby;
    }
    return null;
  }

  _startMatch(lobby) {
    lobby.state    = 'starting';
    lobby.updatedAt = Date.now();
    this.emit('match_starting', lobby);
    logger.info(`[Lobby] Match starting for ${lobby.id}`);
  }

  _cleanup() {
    const now = Date.now();
    for (const [id, lobby] of this._lobbies) {
      if (now - lobby.updatedAt > LOBBY_MAX_IDLE_MS) {
        this._lobbies.delete(id);
        this.emit('lobby_destroyed', { lobbyId: id, reason: 'idle_timeout' });
        logger.info(`[Lobby] Cleaned up idle lobby ${id}`);
      }
    }
  }
}

module.exports = new LobbyService();
