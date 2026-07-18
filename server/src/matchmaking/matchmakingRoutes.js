/**
 * Matchmaking Routes — /api/matchmaking
 */
'use strict';

const express    = require('express');
const { body, query } = require('express-validator');
const { authGuard }   = require('../middleware/authGuard');
const controller      = require('./matchmakingController');

const router = express.Router();
router.use(authGuard);

/**
 * POST /api/matchmaking/queue
 * Body: { mode: string }
 * Join the matchmaking queue.
 */
router.post('/queue', [
  body('mode').notEmpty().withMessage('mode is required'),
], controller.joinQueue);

/**
 * DELETE /api/matchmaking/queue
 * Leave the matchmaking queue.
 */
router.delete('/queue', controller.leaveQueue);

/**
 * GET /api/matchmaking/status
 * Get current queue status for the authenticated player.
 */
router.get('/status', controller.getStatus);

/**
 * GET /api/matchmaking/stats
 * Global queue statistics (public — no auth needed for display).
 */
router.get('/stats', controller.getStats);

module.exports = router;
