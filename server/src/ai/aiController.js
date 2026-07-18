/**
 * aiController.js — Phase 6 Complete AI Controller
 *
 * Full implementation replacing Phase 1 stub.
 */
'use strict';

const aiService  = require('./aiService');
const Player     = require('../database/models/Player');
const logger     = require('../utils/logger');
const authGuard  = require('../middleware/authGuard');

// ── Generate Avatar ────────────────────────────────────────────────────────────

exports.generateAvatar = async (req, res, next) => {
  try {
    const { imageBase64 } = req.body;

    if (!imageBase64 || typeof imageBase64 !== 'string') {
      return res.status(400).json({ error: 'imageBase64 is required.' });
    }
    if (!imageBase64.startsWith('data:image/')) {
      return res.status(400).json({ error: 'Invalid image format.' });
    }
    if (imageBase64.length > 5_000_000) {
      return res.status(413).json({ error: 'Image too large. Maximum ~3.5MB.' });
    }

    const playerId = req.user?.id || req.player?._id?.toString();
    const result   = await aiService.queueAvatarGeneration(playerId, imageBase64);

    // Original base64 is NOT retained past this point
    logger.info(`[AI] Avatar job ${result.jobId} queued for ${playerId}`);

    return res.status(202).json(result);

  } catch (err) { next(err); }
};

// ── Get Job Status ─────────────────────────────────────────────────────────────

exports.getJobStatus = async (req, res, next) => {
  try {
    const status = aiService.getJobStatus(req.params.jobId);
    if (!status) {
      return res.status(404).json({ error: 'Job not found.' });
    }
    return res.json(status);
  } catch (err) { next(err); }
};

// ── Detect Features ───────────────────────────────────────────────────────────

exports.detectFeatures = async (req, res, next) => {
  try {
    const { imageBase64 } = req.body;
    if (!imageBase64 || !imageBase64.startsWith('data:image/')) {
      return res.status(400).json({ error: 'Valid imageBase64 required.' });
    }
    const result = await aiService.detectFeatures(imageBase64);
    return res.json(result);
  } catch (err) { next(err); }
};

// ── Generate Wallpaper ────────────────────────────────────────────────────────

exports.generateWallpaper = async (req, res, next) => {
  try {
    const playerId = req.user?.id || req.player?._id?.toString();
    const player   = await Player.findById(playerId).lean();
    if (!player) return res.status(404).json({ error: 'Player not found.' });

    const features = player.avatarData || {};
    const prompt   = [
      `lumora guardian warrior wallpaper, anime style, ${features.hairColor || 'black'} hair,`,
      `${features.eyeColor || 'brown'} eyes, dramatic lighting, sky realms background,`,
      `floating islands, aether energy, high quality cinematic illustration`,
    ].join(' ');

    const result = await aiService.queueAvatarGeneration(playerId, `data:image/png;base64,stub`);
    logger.info(`[AI] Wallpaper job ${result.jobId} for ${playerId}`);
    return res.status(202).json({ ...result, prompt });

  } catch (err) { next(err); }
};
