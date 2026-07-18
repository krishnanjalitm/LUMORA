/**
 * gameSessionHandler.js — Server-Side Game Session Manager
 *
 * Extends the Socket.IO /game namespace to handle:
 *   • Game room creation and join events from matched players
 *   • Relaying ENet session info (IP + port) to clients
 *   • In-game chat, quick-chat, emotes during a match
 *   • Kill feed, score updates, and match lifecycle events
 *   • Player reconnection to an active session
 *   • Graceful match cleanup on all players disconnect
 *
 * Architecture note:
 *   The actual authoritative physics loop runs inside Godot's ENet host
 *   (GameSession.gd on the hosting peer or dedicated server).
 *   This Node.js layer handles signalling, session brokering, and
 *   persistent score/XP writes to MongoDB after match end.
 */

'use strict';

const logger           = require('../utils/logger');
const lobbyService     = require('../lobby/lobbyService');
const { v4: uuidv4 }  = require('uuid');

// Active sessions: sessionId → { players, roomCode, mode, startedAt, scores }
const activeSessions = new Map();

/**
 * Register game-namespace event handlers on the Socket.IO server.
 * Called once from socketServer.js after the main connection handler.
 *
 * @param {import('socket.io').Server} io
 * @param {Map<string,string>} playerSockets   playerId → socket.id
 */
function registerGameHandlers(io, playerSockets) {

  // ── Namespace: /game ────────────────────────────────────────────────────────

  const gameNs = io.of('/game');

  gameNs.use((socket, next) => {
    // Reuse the same JWT auth already validated in main namespace
    const token = socket.handshake.auth?.token;
    if (!token) return next(new Error('Auth required.'));
    try {
      const jwt     = require('jsonwebtoken');
      const payload = jwt.verify(token, process.env.JWT_SECRET);
      socket.playerId = payload.sub;
      return next();
    } catch {
      return next(new Error('Invalid token.'));
    }
  });

  gameNs.on('connection', (socket) => {
    const playerId = socket.playerId;
    logger.info(`[Game] ${playerId} connected to /game namespace`);

    // ── Session Join ────────────────────────────────────────────────────────

    /**
     * Client sends game:join when the lobby transitions to in-game.
     * Server responds with game:session_info containing ENet host details.
     */
    socket.on('game:join', ({ sessionId }) => {
      const session = activeSessions.get(sessionId);
      if (!session) {
        socket.emit('game:error', { message: 'Session not found.' });
        return;
      }
      if (!session.players.includes(playerId)) {
        socket.emit('game:error', { message: 'Not in this session.' });
        return;
      }

      socket.join(`game:${sessionId}`);
      session.sockets = session.sockets || {};
      session.sockets[playerId] = socket.id;

      // Determine if this player is the ENet host
      const isHost = session.hostId === playerId;

      socket.emit('game:session_info', {
        sessionId,
        server_ip:   process.env.ENET_HOST_IP   || '127.0.0.1',
        server_port: process.env.ENET_HOST_PORT  || 7777,
        is_host:     isHost,
        players:     session.players,
        mode:        session.mode,
        map_id:      session.mapId,
        spawn_positions: session.spawnPositions || {},
      });

      logger.info(`[Game] ${playerId} joined session ${sessionId} (host=${isHost})`);
    });

    // ── Reconnect ───────────────────────────────────────────────────────────

    socket.on('game:reconnect', ({ sessionId }) => {
      const session = activeSessions.get(sessionId);
      if (!session || !session.players.includes(playerId)) {
        socket.emit('game:error', { message: 'Cannot rejoin session.' });
        return;
      }
      socket.join(`game:${sessionId}`);
      session.sockets = session.sockets || {};
      session.sockets[playerId] = socket.id;

      // Re-send session info so client can re-connect ENet
      socket.emit('game:session_info', {
        sessionId,
        server_ip:   process.env.ENET_HOST_IP  || '127.0.0.1',
        server_port: process.env.ENET_HOST_PORT || 7777,
        is_host:     session.hostId === playerId,
        players:     session.players,
        mode:        session.mode,
        map_id:      session.mapId,
        is_reconnect: true,
      });

      gameNs.to(`game:${sessionId}`).emit('game:player_reconnected', { playerId });
      logger.info(`[Game] ${playerId} reconnected to session ${sessionId}`);
    });

    // ── In-Game Chat ────────────────────────────────────────────────────────

    socket.on('game:chat', ({ sessionId, message }) => {
      if (typeof message !== 'string' || message.length > 150) return;
      gameNs.to(`game:${sessionId}`).emit('game:chat', {
        from:    playerId,
        message: message.trim().substring(0, 150),
        ts:      Date.now(),
      });
    });

    socket.on('game:quick_chat', ({ sessionId, key }) => {
      gameNs.to(`game:${sessionId}`).emit('game:quick_chat', {
        from: playerId,
        key,
        ts:   Date.now(),
      });
    });

    socket.on('game:emote', ({ sessionId, emoteId }) => {
      gameNs.to(`game:${sessionId}`).emit('game:emote', {
        from:    playerId,
        emoteId,
      });
    });

    // ── Score Events (sent by ENet host to relay to all) ────────────────────

    socket.on('game:kill', ({ sessionId, killerId, victimId, weaponId }) => {
      const session = activeSessions.get(sessionId);
      if (!session || session.hostId !== playerId) return;

      // Update score
      session.scores = session.scores || {};
      session.scores[killerId] = (session.scores[killerId] || 0) + 1;

      gameNs.to(`game:${sessionId}`).emit('game:kill_feed', {
        killerId, victimId, weaponId,
        scores: session.scores,
      });
    });

    // ── Match End ───────────────────────────────────────────────────────────

    socket.on('game:match_end', ({ sessionId, results }) => {
      const session = activeSessions.get(sessionId);
      if (!session || session.hostId !== playerId) return;

      gameNs.to(`game:${sessionId}`).emit('game:match_ended', {
        results,
        scores: session.scores || {},
        duration: (Date.now() - session.startedAt) / 1000,
      });

      // Persist XP/coins via progressionService (async, fire-and-forget)
      _persistMatchResults(sessionId, results, session).catch(
        (err) => logger.error('[Game] persist match results error', err)
      );

      activeSessions.delete(sessionId);
      logger.info(`[Game] Session ${sessionId} ended.`);
    });

    // ── Disconnect ──────────────────────────────────────────────────────────

    socket.on('disconnect', (reason) => {
      // Notify session peers of disconnect
      for (const [sid, session] of activeSessions) {
        if (!session.players.includes(playerId)) continue;
        gameNs.to(`game:${sid}`).emit('game:player_disconnected', { playerId, reason });
        logger.info(`[Game] ${playerId} disconnected from session ${sid}: ${reason}`);
        break;
      }
    });
  });

  // ── Lobby → Session Transition ────────────────────────────────────────────

  /**
   * Called by lobbyService 'match_starting' event.
   * Creates a session record and notifies players to connect to the ENet host.
   */
  lobbyService.on('match_starting', (lobby) => {
    const sessionId = uuidv4();
    const spawnPositions = _generateSpawnPositions(lobby.players);

    const session = {
      id:             sessionId,
      lobbyId:        lobby.id,
      hostId:         lobby.hostId,
      players:        lobby.players.map((p) => p.id),
      mode:           lobby.mode,
      mapId:          lobby.mapId || 0,
      startedAt:      Date.now(),
      scores:         {},
      spawnPositions,
    };
    activeSessions.set(sessionId, session);

    // Tell every player to join the session
    for (const player of lobby.players) {
      const socketId = playerSockets.get(player.id);
      if (socketId) {
        io.to(socketId).emit('game:session_ready', { sessionId });
      }
    }

    logger.info(`[Game] Session ${sessionId} created from lobby ${lobby.id}`);
  });
}

// ── Helpers ──────────────────────────────────────────────────────────────────

/**
 * Generate spread spawn positions for N players.
 * @param {Array<{id:string}>} players
 * @returns {Object} playerId → {x, y}
 */
function _generateSpawnPositions(players) {
  const positions = {};
  const SPREAD    = 180;
  const BASE_Y    = 300;
  const total     = players.length;
  players.forEach((p, i) => {
    const x = (i - (total - 1) / 2) * SPREAD;
    positions[p.id] = { x, y: BASE_Y };
  });
  return positions;
}

/**
 * Persist match XP/coin rewards to MongoDB.
 * @param {string} sessionId
 * @param {Object} results   playerId → { kills, deaths, damage }
 * @param {Object} session
 */
async function _persistMatchResults(sessionId, results, session) {
  const Player = require('../database/models/Player');
  const C      = require('../utils/constants');

  for (const [playerId, stats] of Object.entries(results)) {
    const xpGained    = C.XP_WIN + (stats.kills || 0) * C.XP_KILL;
    const coinsGained = C.COINS_WIN;

    await Player.findOneAndUpdate(
      { _id: playerId },
      {
        $inc: {
          xp:       xpGained,
          coins:    coinsGained,
          'stats.kills':  stats.kills  || 0,
          'stats.deaths': stats.deaths || 0,
          'stats.wins':   1,
        },
      }
    );
  }
  logger.info(`[Game] Persisted results for session ${sessionId}`);
}

module.exports = { registerGameHandlers, activeSessions };
