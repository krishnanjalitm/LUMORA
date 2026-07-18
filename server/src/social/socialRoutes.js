/**
 * socialRoutes.js — REST API for Social Features
 *
 * Routes:
 *   GET  /api/social/friends            — get friend list
 *   POST /api/social/friends/request    — send friend request
 *   POST /api/social/friends/respond    — accept or decline
 *   DELETE /api/social/friends/:friendId — unfriend
 *   GET  /api/social/search?q=          — search players
 *   GET  /api/social/online-count       — lobby online count
 */

'use strict';

const router         = require('express').Router();
const authGuard      = require('../middleware/authGuard');
const friendsService  = require('./friendsService');
const { getLobbyCount } = require('./presenceHandler');
const logger         = require('../utils/logger');

// All social routes require authentication
router.use(authGuard);

// ── Friend List ───────────────────────────────────────────────────────────────

router.get('/friends', async (req, res) => {
  try {
    const friends = await friendsService.getFriendList(req.user.id);
    res.json({ ok: true, friends });
  } catch (err) {
    logger.error('[SocialRoutes] GET /friends error:', err);
    res.status(500).json({ ok: false, reason: 'server_error' });
  }
});

// ── Send Friend Request ───────────────────────────────────────────────────────

router.post('/friends/request', async (req, res) => {
  const { target_id } = req.body;
  if (!target_id) {
    return res.status(400).json({ ok: false, reason: 'missing_target_id' });
  }
  const result = await friendsService.sendFriendRequest(req.user.id, target_id);
  res.json(result);
});

// ── Respond to Friend Request ─────────────────────────────────────────────────

router.post('/friends/respond', async (req, res) => {
  const { from_id, accepted } = req.body;
  if (!from_id || accepted === undefined) {
    return res.status(400).json({ ok: false, reason: 'missing_params' });
  }
  const result = await friendsService.respondFriendRequest(req.user.id, from_id, !!accepted);
  res.json(result);
});

// ── Unfriend ──────────────────────────────────────────────────────────────────

router.delete('/friends/:friendId', async (req, res) => {
  const result = await friendsService.removeFriend(req.user.id, req.params.friendId);
  res.json(result);
});

// ── Search Players ────────────────────────────────────────────────────────────

router.get('/search', async (req, res) => {
  const query = req.query.q || '';
  if (query.length < 2) {
    return res.status(400).json({ ok: false, reason: 'query_too_short' });
  }
  const results = await friendsService.searchPlayers(query, req.user.id);
  res.json({ ok: true, results });
});

// ── Online Count ──────────────────────────────────────────────────────────────

router.get('/online-count', (_req, res) => {
  res.json({ ok: true, count: getLobbyCount() });
});

module.exports = router;
