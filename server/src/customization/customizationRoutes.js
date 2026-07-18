/**
 * customizationRoutes.js — Phase 7 Customization API Routes
 */
'use strict';

const express    = require('express');
const authGuard  = require('../middleware/authGuard');
const ctrl       = require('./customizationController');

const router = express.Router();
router.use(authGuard);

router.get('/inventory',       ctrl.getInventory);
router.post('/equip',          ctrl.equipCosmetic);
router.post('/loadout',        ctrl.saveLoadout);
router.post('/avatar',         ctrl.updateAvatarData);
router.get('/catalogue',       ctrl.getCatalogue);
router.post('/purchase',       ctrl.purchaseItem);

module.exports = router;
