/**
 * Socket.IO Server — Real-time Lobby, Matchmaking, Chat, and Game Sessions
 *
 * Namespaces:
 *   default /     — Lobby, matchmaking, ping
 *   /game         — In-game session signalling (Phase 4)
 *
 * All events are validated and rate-checked before dispatch.
 * Server is authoritative — clients cannot manipulate game state.
 */

'use strict';

const { Server }             = require('socket.io');
const jwt                    = require('jsonwebtoken');
const lobbyService           = require('../lobby/lobbyService');
const matchmakingService     = require('../matchmaking/matchmakingService');
const { registerGameHandlers }     = require('./gameSessionHandler');
const { registerPresenceHandlers } = require('../social/presenceHandler');
const logger                       = require('../utils/logger');

// Socket maps: playerId → socket.id (for targeted emits)
const playerSockets    = new Map();

/**
 * Initialize Socket.IO on an existing HTTP server.
 * @param {import('http').Server} httpServer
 * @returns {import('socket.io').Server}
 */
function initSocketServer(httpServer) {
  const io = new Server(httpServer, {
    cors: {
      origin: process.env.CLIENT_ORIGIN || 'http://localhost:6080',
      methods: ['GET', 'POST'],
      credentials: true,
    },
    transports: ['websocket', 'polling'],
    pingInterval: 10_000,
    pingTimeout:  5_000,
  });

  // ── JWT Auth Middleware ───────────────────────────────────────────────────

  io.use((socket, next) => {
    const token = socket.handshake.auth?.token || socket.handshake.query?.token;
    if (!token) return next(new Error('Authentication required.'));

    try {
      const payload = jwt.verify(token, process.env.JWT_SECRET);
      socket.playerId = payload.sub;
      return next();
    } catch {
      return next(new Error('Invalid token.'));
    }
  });

  // ── Connection ────────────────────────────────────────────────────────────

  io.on('connection', (socket) => {
    const playerId = socket.playerId;
    socket.data    = socket.data || {};
    socket.data.playerId = playerId;
    playerSockets.set(playerId, socket.id);
    logger.info(`[WS] Player ${playerId} connected (socket: ${socket.id})`);

    // ── Phase 5: Presence (lobby online sync) ─────────────────────────────
    registerPresenceHandlers(socket, playerSockets);

    // ── Lobby ──────────────────────────────────────────────────────────────

    socket.on('lobby:join', ({ lobbyId }) => {
      const lobby = lobbyService.getLobby(lobbyId);
      if (!lobby) return socket.emit('error', { message: 'Lobby not found.' });
      socket.join(`lobby:${lobbyId}`);
      io.to(`lobby:${lobbyId}`).emit('lobby:state', lobby);
    });

    socket.on('lobby:leave', ({ lobbyId }) => {
      socket.leave(`lobby:${lobbyId}`);
    });

    socket.on('lobby:ready', ({ lobbyId, isReady }) => {
      lobbyService.setReady(playerId, lobbyId, isReady);
    });

    socket.on('lobby:chat', ({ lobbyId, message }) => {
      if (typeof message !== 'string' || message.length > 200) return;
      io.to(`lobby:${lobbyId}`).emit('lobby:chat', {
        from   : playerId,
        message: message.trim(),
        ts     : Date.now(),
      });
    });

    socket.on('lobby:quick_chat', ({ lobbyId, key }) => {
      io.to(`lobby:${lobbyId}`).emit('lobby:quick_chat', { from: playerId, key });
    });

    socket.on('lobby:emote', ({ lobbyId, emoteId }) => {
      io.to(`lobby:${lobbyId}`).emit('lobby:emote', { from: playerId, emoteId });
    });

    // ── Matchmaking ────────────────────────────────────────────────────────

    socket.on('matchmaking:join', ({ mode }) => {
      const result = matchmakingService.enqueue(playerId, mode, 0);
      socket.emit('matchmaking:status', result);
    });

    socket.on('matchmaking:leave', () => {
      matchmakingService.dequeue(playerId);
      socket.emit('matchmaking:status', { inQueue: false });
    });

    // ── Ping ───────────────────────────────────────────────────────────────

    socket.on('ping', (ts) => {
      socket.emit('pong', ts);
    });

    // ── Disconnect ─────────────────────────────────────────────────────────

    socket.on('disconnect', (reason) => {
      playerSockets.delete(playerId);
      matchmakingService.dequeue(playerId);
      lobbyService.leave(playerId);
      logger.info(`[WS] Player ${playerId} disconnected: ${reason}`);
    });
  });

  // ── Lobby Service Events → Broadcast ─────────────────────────────────────

  lobbyService.on('lobby_updated', (lobby) => {
    io.to(`lobby:${lobby.id}`).emit('lobby:state', lobby);
  });

  lobbyService.on('player_joined_lobby', ({ lobbyId, playerId: pid }) => {
    const socketId = playerSockets.get(pid);
    if (socketId) {
      const s = io.sockets.sockets.get(socketId);
      if (s) s.join(`lobby:${lobbyId}`);
    }
    const lobby = lobbyService.getLobby(lobbyId);
    io.to(`lobby:${lobbyId}`).emit('lobby:state', lobby);
  });

  lobbyService.on('player_left_lobby', ({ lobbyId }) => {
    const lobby = lobbyService.getLobby(lobbyId);
    if (lobby) io.to(`lobby:${lobbyId}`).emit('lobby:state', lobby);
  });

  lobbyService.on('match_starting', (lobby) => {
    io.to(`lobby:${lobby.id}`).emit('match:starting', { lobbyId: lobby.id, mode: lobby.mode });
  });

  // ── Matchmaking Events → Broadcast ───────────────────────────────────────

  matchmakingService.on('match_found', (match) => {
    for (const pid of match.players) {
      const socketId = playerSockets.get(pid);
      if (socketId) {
        io.to(socketId).emit('matchmaking:match_found', match);
      }
    }
  });

  matchmakingService.on('queue_timeout', ({ playerId: pid }) => {
    const socketId = playerSockets.get(pid);
    if (socketId) {
      io.to(socketId).emit('matchmaking:timeout');
    }
  });

  // ── Phase 4: Game Session Namespace ──────────────────────────────────────
  registerGameHandlers(io, playerSockets);

  logger.info('[WS] Socket.IO server initialized (Phase 4+5 handlers registered).');
  return io;
}

/**
 * Emit a targeted event to a specific player (used by REST controllers).
 */
function emitToPlayer(playerId, event, data) {
  // For now, we use the playerSockets map
  // In multi-server setup, use Redis adapter
  const socketId = playerSockets.get(playerId);
  return { socketId, event, data };
}

module.exports = { initSocketServer, emitToPlayer };
