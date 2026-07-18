/**
 * matchmakingController.js — Phase 8 Matchmaking REST API
 */
'use strict';

const matchmakingService = require('./matchmakingService');
const logger             = require('../utils/logger');

exports.joinQueue = async (req, res, next) => {
  try {
    const { mode, rank_tier } = req.body;
    const playerId = req.user.id;
    const result   = matchmakingService.enqueue(playerId, mode || 'FFA', 0);
    return res.json(result);
  } catch (err) { next(err); }
};

exports.leaveQueue = async (req, res, next) => {
  try {
    matchmakingService.dequeue(req.user.id);
    return res.json({ ok: true });
  } catch (err) { next(err); }
};

exports.getStatus = async (req, res, next) => {
  try {
    return res.json(matchmakingService.getQueueStatus(req.user.id));
  } catch (err) { next(err); }
};
