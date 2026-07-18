/**
 * aiRoutes.js — Phase 6 AI API Routes
 */
'use strict';

const express    = require('express');
const authGuard  = require('../middleware/authGuard');
const controller = require('./aiController');

const router = express.Router();
router.use(authGuard);

router.post('/avatar/generate',        controller.generateAvatar);
router.get('/avatar/status/:jobId',    controller.getJobStatus);
router.post('/avatar/detect-features', controller.detectFeatures);
router.post('/wallpaper/generate',     controller.generateWallpaper);

module.exports = router;
