/**
 * progressionRoutes.js — Phase 9 Progression API
 */
'use strict';

const express   = require('express');
const authGuard = require('../middleware/authGuard');
const ctrl      = require('./progressionController');

const router = express.Router();
router.use(authGuard);

router.get('/profile',          ctrl.getProfile);
router.post('/match-end',       ctrl.matchEnd);
router.patch('/display-name',   ctrl.updateDisplayName);
router.get('/leaderboard',      ctrl.getLeaderboard);
router.post('/battle-pass/activate', ctrl.activatePremiumPass);

module.exports = router;
