/**
 * progressionController.js — Phase 9 Full Progression API
 *
 * Handles XP, leveling, rank points, coins, battle pass, missions.
 */
'use strict';

const Player = require('../database/models/Player');
const logger  = require('../utils/logger');

const XP_PER_LEVEL_BASE   = 500;
const XP_PER_LEVEL_GROWTH = 150;

// ── Match End — Award XP/Coins/Rank ──────────────────────────────────────────

exports.matchEnd = async (req, res, next) => {
  try {
    const { xp_earned, coins_earned, rp_delta, kills, won } = req.body;
    const player = await Player.findById(req.user.id);
    if (!player) return res.status(404).json({ error: 'Player not found.' });

    // Apply XP + level up
    player.xp += (xp_earned || 0);
    let leveled_up = false;
    while (player.xp >= _xpToNextLevel(player.level)) {
      player.xp    -= _xpToNextLevel(player.level);
      player.level  = Math.min(100, player.level + 1);
      leveled_up    = true;
    }
    player.xpToNextLevel = _xpToNextLevel(player.level);

    // Apply coins
    player.coins = Math.max(0, player.coins + (coins_earned || 0));

    // Apply rank points
    const old_rp = player.stats.rankPoints || 0;
    player.stats.rankPoints = Math.max(0, old_rp + (rp_delta || 0));
    player.stats.rankTier   = _tierFromPoints(player.stats.rankPoints);

    // Update stats
    player.stats.kills   = (player.stats.kills   || 0) + (kills || 0);
    player.stats.matches = (player.stats.matches  || 0) + 1;
    if (won) player.stats.wins = (player.stats.wins || 0) + 1;
    player.stats.deaths  = (player.stats.deaths   || 0); // combat server reports this separately
    player.recalculateStats();
    player.markModified('stats');

    // Battle pass
    const bp_xp_per_tier = 1000;
    const total_bp_xp    = (player.battlePassTier * bp_xp_per_tier) + Math.floor((xp_earned || 0) / 2);
    const new_bp_tier    = Math.min(50, Math.floor(total_bp_xp / bp_xp_per_tier));
    const bp_tier_up     = new_bp_tier > player.battlePassTier;
    player.battlePassTier = new_bp_tier;

    await player.save();
    logger.info(`[Progression] ${req.user.id} +${xp_earned}xp level=${player.level} rp=${player.stats.rankPoints}`);

    return res.json({
      ok:            true,
      new_level:     player.level,
      new_xp:        player.xp,
      new_coins:     player.coins,
      new_rp:        player.stats.rankPoints,
      new_rank_tier: player.stats.rankTier,
      bp_tier:       player.battlePassTier,
      leveled_up,
      bp_tier_up,
    });
  } catch (err) { next(err); }
};

// ── Get Profile ───────────────────────────────────────────────────────────────

exports.getProfile = async (req, res, next) => {
  try {
    const player = await Player.findById(req.user.id)
      .select('-passwordHash -email -googleId -discordId')
      .lean();
    if (!player) return res.status(404).json({ error: 'Player not found.' });
    return res.json(player);
  } catch (err) { next(err); }
};

// ── Update Display Name ───────────────────────────────────────────────────────

exports.updateDisplayName = async (req, res, next) => {
  try {
    const { name } = req.body;
    if (!name || name.trim().length < 3 || name.trim().length > 24) {
      return res.status(400).json({ error: 'Name must be 3–24 characters.' });
    }
    await Player.findByIdAndUpdate(req.user.id, { displayName: name.trim() });
    return res.json({ ok: true, displayName: name.trim() });
  } catch (err) { next(err); }
};

// ── Leaderboard ───────────────────────────────────────────────────────────────

exports.getLeaderboard = async (req, res, next) => {
  try {
    const category = req.query.category || 'global';
    const page     = Math.max(0, parseInt(req.query.page, 10) || 0);
    const limit    = 50;

    let query = {};
    if (category === 'friends') {
      const me = await Player.findById(req.user.id).select('friends').lean();
      query._id = { $in: [...(me.friends || []), req.user.id] };
    }

    const entries = await Player.find(query)
      .sort({ 'stats.rankPoints': -1 })
      .skip(page * limit)
      .limit(limit)
      .select('displayName level stats.rankPoints stats.rankTier avatarUrl')
      .lean();

    // Find requester's own rank
    const my_position = await Player.countDocuments({
      'stats.rankPoints': { $gt: (await Player.findById(req.user.id).lean())?.stats?.rankPoints || 0 }
    }) + 1;

    return res.json({
      ok: true,
      entries: entries.map((p, i) => ({
        player_id: p._id.toString(),
        name:      p.displayName,
        level:     p.level,
        score:     p.stats?.rankPoints || 0,
        rank_tier: p.stats?.rankTier || 'Unranked',
        avatar:    p.avatarUrl || '',
        position:  page * limit + i + 1,
      })),
      my_rank:  my_position,
    });
  } catch (err) { next(err); }
};

// ── Battle Pass ───────────────────────────────────────────────────────────────

exports.activatePremiumPass = async (req, res, next) => {
  try {
    const player = await Player.findById(req.user.id);
    if (!player) return res.status(404).json({ error: 'Player not found.' });
    if (player.crystals < 800) return res.status(402).json({ error: 'Need 800 Crystals.' });

    player.crystals       -= 800;
    player.battlePassActive = true;
    player.battlePassExpiry = new Date(Date.now() + 90 * 24 * 60 * 60 * 1000); // 90 days
    await player.save();

    return res.json({ ok: true, expires: player.battlePassExpiry });
  } catch (err) { next(err); }
};

// ── Helpers ───────────────────────────────────────────────────────────────────

function _xpToNextLevel(level) {
  return XP_PER_LEVEL_BASE + (level - 1) * XP_PER_LEVEL_GROWTH;
}

function _tierFromPoints(points) {
  if (points >= 5000) return 'Lumora';
  if (points >= 3500) return 'Diamond';
  if (points >= 2500) return 'Platinum';
  if (points >= 1500) return 'Gold';
  if (points >= 700)  return 'Silver';
  if (points >= 200)  return 'Bronze';
  return 'Unranked';
}
