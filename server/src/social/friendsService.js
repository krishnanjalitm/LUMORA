/**
 * friendsService.js — Social & Friends Data Layer
 *
 * Handles:
 *   - Friend list CRUD (add / remove / block)
 *   - Pending friend request tracking
 *   - Online status cache (delegates live events to presenceHandler)
 *   - Player search by display name
 */

'use strict';

const { EventEmitter } = require('events');
const Player = require('../database/models/Player');
const logger  = require('../utils/logger');

class FriendsService extends EventEmitter {
  constructor() {
    super();
    /** Map<playerId, Set<friendId>> — in-memory online status cache */
    this._onlinePlayers = new Map();
  }

  // ── Player Search ──────────────────────────────────────────────────────────

  /**
   * Search players by display name (case-insensitive, prefix match).
   * Returns up to 10 results excluding the requester.
   */
  async searchPlayers(query, requesterId) {
    if (!query || query.trim().length < 2) return [];
    try {
      const players = await Player.find(
        { displayName: new RegExp('^' + query.trim(), 'i'), _id: { $ne: requesterId } },
        { displayName: 1, level: 1, title: 1, avatarUrl: 1 }
      ).limit(10).lean();

      return players.map(p => ({
        player_id:    p._id.toString(),
        name:         p.displayName,
        level:        p.level,
        title:        p.title || '',
        avatar:       p.avatarUrl || '',
        is_online:    this._onlinePlayers.has(p._id.toString()),
      }));
    } catch (err) {
      logger.error('[FriendsService] searchPlayers error:', err);
      return [];
    }
  }

  // ── Friend Requests ────────────────────────────────────────────────────────

  /**
   * Send a friend request from senderId → targetId.
   * Emits 'friend_request' with { senderId, senderName, targetId }.
   */
  async sendFriendRequest(senderId, targetId) {
    if (senderId === targetId) {
      return { ok: false, reason: 'cannot_add_self' };
    }
    try {
      const [sender, target] = await Promise.all([
        Player.findById(senderId).lean(),
        Player.findById(targetId).lean(),
      ]);
      if (!target) return { ok: false, reason: 'player_not_found' };

      const alreadyFriends = (sender.friends || []).includes(targetId);
      if (alreadyFriends) return { ok: false, reason: 'already_friends' };

      const alreadyPending = (target.pendingFriendRequests || []).includes(senderId);
      if (alreadyPending) return { ok: false, reason: 'already_pending' };

      await Player.findByIdAndUpdate(targetId, {
        $addToSet: { pendingFriendRequests: senderId },
      });

      this.emit('friend_request', {
        senderId,
        senderName: sender.displayName,
        targetId,
      });
      return { ok: true };
    } catch (err) {
      logger.error('[FriendsService] sendFriendRequest error:', err);
      return { ok: false, reason: 'server_error' };
    }
  }

  /**
   * Respond to a friend request.
   * If accepted: both players' friend arrays are updated.
   */
  async respondFriendRequest(targetId, senderId, accepted) {
    try {
      await Player.findByIdAndUpdate(targetId, {
        $pull: { pendingFriendRequests: senderId },
      });

      if (accepted) {
        await Promise.all([
          Player.findByIdAndUpdate(targetId, { $addToSet: { friends: senderId } }),
          Player.findByIdAndUpdate(senderId,  { $addToSet: { friends: targetId } }),
        ]);

        const [target, sender] = await Promise.all([
          Player.findById(targetId).lean(),
          Player.findById(senderId).lean(),
        ]);

        this.emit('friend_response', {
          targetId,
          targetName: target?.displayName || 'Guardian',
          senderId,
          senderName: sender?.displayName || 'Guardian',
          accepted: true,
        });
      } else {
        this.emit('friend_response', { targetId, senderId, accepted: false });
      }
      return { ok: true };
    } catch (err) {
      logger.error('[FriendsService] respondFriendRequest error:', err);
      return { ok: false, reason: 'server_error' };
    }
  }

  // ── Friend List ────────────────────────────────────────────────────────────

  /**
   * Get the full friend list for a player with online status.
   */
  async getFriendList(playerId) {
    try {
      const player = await Player.findById(playerId)
        .populate('friends', 'displayName level title avatarUrl')
        .lean();

      if (!player) return [];

      return (player.friends || []).map(f => ({
        id:       f._id.toString(),
        name:     f.displayName,
        level:    f.level,
        title:    f.title || '',
        avatar:   f.avatarUrl || '',
        status:   this._onlinePlayers.has(f._id.toString()) ? 'online' : 'offline',
      }));
    } catch (err) {
      logger.error('[FriendsService] getFriendList error:', err);
      return [];
    }
  }

  /**
   * Remove a friend (mutual unfriend).
   */
  async removeFriend(playerId, friendId) {
    try {
      await Promise.all([
        Player.findByIdAndUpdate(playerId, { $pull: { friends: friendId } }),
        Player.findByIdAndUpdate(friendId, { $pull: { friends: playerId } }),
      ]);
      return { ok: true };
    } catch (err) {
      logger.error('[FriendsService] removeFriend error:', err);
      return { ok: false, reason: 'server_error' };
    }
  }

  // ── Online Status Cache ────────────────────────────────────────────────────

  markOnline(playerId) {
    this._onlinePlayers.set(playerId, Date.now());
  }

  markOffline(playerId) {
    this._onlinePlayers.delete(playerId);
  }

  isOnline(playerId) {
    return this._onlinePlayers.has(playerId);
  }

  getOnlineCount() {
    return this._onlinePlayers.size;
  }
}

module.exports = new FriendsService();
