/**
 * Lobby Routes — /api/lobby
 * Create, join, leave, list rooms
 */
'use strict';

const express    = require('express');
const { body }   = require('express-validator');
const { authGuard } = require('../middleware/authGuard');
const controller    = require('./lobbyController');

const router = express.Router();
router.use(authGuard);

router.post('/create',        [body('mode').notEmpty(), body('isPrivate').isBoolean().optional()], controller.create);
router.post('/join',          [body('code').notEmpty()], controller.join);
router.post('/leave',         controller.leave);
router.get('/list',           controller.list);
router.get('/:lobbyId',       controller.getLobby);
router.post('/:lobbyId/ready', controller.setReady);

module.exports = router;
