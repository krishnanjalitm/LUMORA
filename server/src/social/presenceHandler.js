/**
 * presenceHandler.js — Lobby Presence WebSocket Handler
 *
 * Handles real-time lobby presence events over the WebSocket channel:
 *   presence.enter     — player entered lobby
 *   presence.leave     — player left lobby
 *   presence.move      — position update (throttled)
 *   presence.emote     — emote broadcast
 *   presence.heartbeat — keep-alive / re-announce
 *
 * Broadcasts to all other connected clients in the lobby.
 */

'use strict';

const logger        = require('../utils/logger');
const friendsService = require('./friendsService');

/** Map<playerId, { socketId, name, level, avatar, title, x, y, lastSeen }> */
const lobbyPlayers = new Map();

/** Map<playerId, socketId> */
const playerSockets = new Map();

/**
 * Register presence handlers on a connected socket.
 * @param {Socket} socket — Socket.IO socket
 * @param {Map}    allSockets — reference to the master socket map from socketServer
 */
function registerPresenceHandlers(socket, allSockets) {
  const playerId = socket.data?.playerId;
  if (!playerId) return;

  // ── Enter Lobby ────────────────────────────────────────────────────────────

  socket.on('presence', (data) => {
    const action = data?.action;
    if (!action) return;

    switch (action) {
      case 'enter': {
        const info = {
          socketId: socket.id,
          name:     data.name     || 'Guardian',
          level:    data.level    || 1,
          avatar:   data.avatar   || '',
          title:    data.title    || '',
          x: 0, y: 0,
          lastSeen: Date.now(),
        };
        lobbyPlayers.set(playerId, info);
        playerSockets.set(playerId, socket.id);
        friendsService.markOnline(playerId);

        // Send snapshot of all current players to the newcomer
        const snapshot = [];
        for (const [pid, pdata] of lobbyPlayers) {
          if (pid !== playerId) {
            snapshot.push({ id: pid, ...pdata });
          }
        }
        socket.emit('presence', {
          action: 'snapshot',
          players: snapshot,
        });

        // Announce newcomer to everyone else
        socket.broadcast.emit('presence', {
          action:    'enter',
          player_id: playerId,
          name:      info.name,
          level:     info.level,
          avatar:    info.avatar,
          title:     info.title,
        });

        logger.debug(`[Presence] ${info.name} entered lobby (${lobbyPlayers.size} online)`);
        break;
      }

      case 'leave': {
        _handleLeave(playerId, socket);
        break;
      }

      case 'move': {
        const player = lobbyPlayers.get(playerId);
        if (!player) break;
        player.x = data.x || 0;
        player.y = data.y || 0;
        player.lastSeen = Date.now();
        // Broadcast position to all others
        socket.broadcast.emit('presence', {
          action:    'move',
          player_id: playerId,
          x:         player.x,
          y:         player.y,
        });
        break;
      }

      case 'emote': {
        socket.broadcast.emit('presence', {
          action:    'emote',
          player_id: playerId,
          emote_id:  data.emote_id || 'wave',
        });
        break;
      }

      case 'heartbeat': {
        const player = lobbyPlayers.get(playerId);
        if (player) player.lastSeen = Date.now();
        break;
      }

      default:
        logger.warn(`[Presence] Unknown action: ${action}`);
    }
  });

  // ── Disconnect ─────────────────────────────────────────────────────────────

  socket.on('disconnect', () => {
    _handleLeave(playerId, socket);
  });
}

function _handleLeave(playerId, socket) {
  if (!lobbyPlayers.has(playerId)) return;
  lobbyPlayers.delete(playerId);
  playerSockets.delete(playerId);
  friendsService.markOffline(playerId);

  socket.broadcast.emit('presence', {
    action:    'leave',
    player_id: playerId,
  });

  logger.debug(`[Presence] ${playerId} left lobby (${lobbyPlayers.size} online)`);
}

/**
 * Get current lobby player count.
 */
function getLobbyCount() {
  return lobbyPlayers.size;
}

module.exports = { registerPresenceHandlers, getLobbyCount };
