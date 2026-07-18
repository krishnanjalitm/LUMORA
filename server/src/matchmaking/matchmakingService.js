/**
 * matchmakingService.js — Phase 8 Enhanced Matchmaking
 *
 * Skill-based matchmaking using ELO/rank-point buckets.
 * Supports: 1v1, 2v2, 4v4, FFA, CTF, KOTH, Crystal Rush, Coin Rush
 *
 * Algorithm:
 *   1. Player enters queue with mode + rank tier
 *   2. Match within ±1 rank tier bucket first
 *   3. Expand to ±2 tiers after 15 seconds (flexible matching)
 *   4. Force match after 45 seconds (any rank)
 *   5. Create lobby → emit match_found to all matched players
 */

'use strict';

const { EventEmitter } = require('events');
const { v4: uuidv4 }  = require('uuid');
const logger           = require('../utils/logger');

const MODE_SIZES = {
  '1v1':          2,
  '2v2':          4,
  '4v4':          8,
  'FFA':          6,
  'CTF':          8,
  'KOTH':         6,
  'Crystal Rush': 8,
  'Coin Rush':    6,
};

const RANK_TIERS = ['unranked','bronze','silver','gold','platinum','diamond','lumora'];

class MatchmakingService extends EventEmitter {
  constructor() {
    super();
    /** Map<mode, Map<rankTier, QueueEntry[]>> */
    this._queues  = new Map();
    /** Map<playerId, QueueEntry> */
    this._players = new Map();

    for (const mode of Object.keys(MODE_SIZES)) {
      const tierMap = new Map();
      for (const tier of RANK_TIERS) {
        tierMap.set(tier, []);
      }
      this._queues.set(mode, tierMap);
    }

    // Run matchmaking tick every second
    this._interval = setInterval(() => this._tick(), 1000);
  }

  // ── Public API ─────────────────────────────────────────────────────────────

  /**
   * Add a player to the matchmaking queue.
   */
  enqueue(playerId, mode = 'FFA', rankPoints = 0) {
    if (this._players.has(playerId)) {
      this.dequeue(playerId);
    }

    const tier = this._pointsToTier(rankPoints);
    const modeQueues = this._queues.get(mode) || this._queues.get('FFA');
    const tierQueue  = modeQueues.get(tier) || modeQueues.get('unranked');

    const entry = {
      playerId,
      mode,
      tier,
      rankPoints,
      queuedAt: Date.now(),
      expandLevel: 0,     // 0=strict, 1=±1, 2=any
    };

    tierQueue.push(entry);
    this._players.set(playerId, entry);
    logger.debug(`[MM] ${playerId} queued for ${mode} (${tier})`);
    return { inQueue: true, mode, tier };
  }

  /**
   * Remove a player from queue.
   */
  dequeue(playerId) {
    const entry = this._players.get(playerId);
    if (!entry) return;

    const modeQueues = this._queues.get(entry.mode);
    if (modeQueues) {
      const tierQueue = modeQueues.get(entry.tier);
      if (tierQueue) {
        const idx = tierQueue.findIndex(e => e.playerId === playerId);
        if (idx !== -1) tierQueue.splice(idx, 1);
      }
    }
    this._players.delete(playerId);
  }

  /**
   * Get queue position for a player.
   */
  getQueueStatus(playerId) {
    const entry = this._players.get(playerId);
    if (!entry) return { inQueue: false };
    const elapsed = Math.floor((Date.now() - entry.queuedAt) / 1000);
    return { inQueue: true, mode: entry.mode, tier: entry.tier, elapsed };
  }

  // ── Private: Tick ─────────────────────────────────────────────────────────

  _tick() {
    for (const [mode, tierMap] of this._queues) {
      const needed = MODE_SIZES[mode] || 4;
      this._tryMatch(mode, tierMap, needed);
    }
  }

  _tryMatch(mode, tierMap, needed) {
    // Expand search for players waiting > 15s
    for (const [_tier, queue] of tierMap) {
      for (const entry of queue) {
        const elapsed = (Date.now() - entry.queuedAt) / 1000;
        if (elapsed > 45)       entry.expandLevel = 2;
        else if (elapsed > 15)  entry.expandLevel = 1;
      }
    }

    // Collect all players in this mode across tiers with expand
    for (let tierIdx = 0; tierIdx < RANK_TIERS.length; tierIdx++) {
      const strictPool = [...(tierMap.get(RANK_TIERS[tierIdx]) || [])];

      // Add neighbours based on expand level
      let expandPool = [...strictPool];
      for (const entry of strictPool) {
        if (entry.expandLevel >= 1) {
          if (tierIdx > 0) expandPool = expandPool.concat(tierMap.get(RANK_TIERS[tierIdx - 1]) || []);
          if (tierIdx < RANK_TIERS.length - 1) expandPool = expandPool.concat(tierMap.get(RANK_TIERS[tierIdx + 1]) || []);
        }
        if (entry.expandLevel >= 2) {
          // All tiers
          for (const [, q] of tierMap) expandPool = expandPool.concat(q);
        }
      }

      // De-duplicate
      const seen   = new Set();
      const pool   = expandPool.filter(e => { if (seen.has(e.playerId)) return false; seen.add(e.playerId); return true; });

      if (pool.length >= needed) {
        const matched = pool.slice(0, needed);
        this._createMatch(mode, matched);
        return;
      }
    }
  }

  _createMatch(mode, players) {
    const roomCode = this._generateCode();
    const mapNames = ['Sky Temple','Floating Castle','Sakura Garden','Neon Tokyo','Crystal Cave','Moon Station'];
    const mapName  = mapNames[Math.floor(Math.random() * mapNames.length)];

    const matchData = {
      room_code:    roomCode,
      mode,
      map:          mapName,
      player_count: players.length,
      players:      players.map(p => p.playerId),
    };

    logger.info(`[MM] Match created: ${roomCode} (${mode}, ${players.length} players)`);

    for (const player of players) {
      this.dequeue(player.playerId);
    }

    this.emit('match_found', matchData);
  }

  _generateCode() {
    return Math.random().toString(36).substring(2, 8).toUpperCase();
  }

  _pointsToTier(points) {
    if (points >= 5000) return 'lumora';
    if (points >= 3500) return 'diamond';
    if (points >= 2500) return 'platinum';
    if (points >= 1500) return 'gold';
    if (points >= 700)  return 'silver';
    if (points >= 200)  return 'bronze';
    return 'unranked';
  }
}

module.exports = new MatchmakingService();
