/**
 * Auth Controller — Handler functions for auth routes
 */

'use strict';

const { validationResult } = require('express-validator');
const jwt                  = require('jsonwebtoken');
const { v4: uuidv4 }       = require('uuid');

const Player = require('../database/models/Player');
const logger = require('../utils/logger');

// ── JWT Helpers ───────────────────────────────────────────────────────────────

function signAccessToken(playerId) {
  return jwt.sign(
    { sub: playerId, type: 'access' },
    process.env.JWT_SECRET,
    { expiresIn: process.env.JWT_EXPIRES_IN || '7d' }
  );
}

function signRefreshToken(playerId) {
  return jwt.sign(
    { sub: playerId, type: 'refresh', jti: uuidv4() },
    process.env.JWT_REFRESH_SECRET,
    { expiresIn: process.env.JWT_REFRESH_EXPIRES_IN || '30d' }
  );
}

function buildAuthResponse(player) {
  const accessToken  = signAccessToken(player._id);
  const refreshToken = signRefreshToken(player._id);
  return {
    token        : accessToken,
    refreshToken : refreshToken,
    player       : {
      id               : player._id,
      displayName      : player.displayName,
      email            : player.email,
      title            : player.title,
      level            : player.level,
      xp               : player.xp,
      xpToNextLevel    : player.xpToNextLevel,
      coins            : player.coins,
      crystals         : player.crystals,
      battlePassTier   : player.battlePassTier,
      battlePassActive : player.battlePassActive,
      avatarData       : player.avatarData,
      equippedCosmetics: player.equippedCosmetics,
      stats            : player.stats,
      profileBanner    : player.profileBanner,
      avatarUrl        : player.avatarData?.generatedUrl || '',
    },
  };
}

// ── Handlers ──────────────────────────────────────────────────────────────────

/**
 * POST /api/auth/register
 */
exports.register = async (req, res, next) => {
  try {
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res.status(422).json({ errors: errors.array() });
    }

    const { displayName, email, password } = req.body;

    const existing = await Player.findOne({ email });
    if (existing) {
      return res.status(409).json({ error: 'Email already registered.' });
    }

    const player = new Player({
      displayName,
      email,
      passwordHash: password,   // will be hashed in pre-save hook
    });
    await player.save();

    logger.info(`New player registered: ${player.email}`);
    return res.status(201).json(buildAuthResponse(player));

  } catch (err) {
    next(err);
  }
};


/**
 * POST /api/auth/login
 */
exports.login = async (req, res, next) => {
  try {
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res.status(422).json({ errors: errors.array() });
    }

    const { email, password } = req.body;

    const player = await Player.findOne({ email });
    if (!player || !(await player.comparePassword(password))) {
      return res.status(401).json({ error: 'Invalid email or password.' });
    }

    if (player.isBanned) {
      return res.status(403).json({ error: `Account banned: ${player.banReason}` });
    }

    player.lastLoginAt = new Date();
    player.isOnline    = true;
    await player.save();

    logger.info(`Player logged in: ${player.email}`);
    return res.json(buildAuthResponse(player));

  } catch (err) {
    next(err);
  }
};


/**
 * POST /api/auth/refresh
 */
exports.refreshToken = async (req, res, next) => {
  try {
    const { refreshToken } = req.body;
    if (!refreshToken) {
      return res.status(400).json({ error: 'Refresh token required.' });
    }

    let payload;
    try {
      payload = jwt.verify(refreshToken, process.env.JWT_REFRESH_SECRET);
    } catch {
      return res.status(401).json({ error: 'Invalid or expired refresh token.' });
    }

    if (payload.type !== 'refresh') {
      return res.status(401).json({ error: 'Token type mismatch.' });
    }

    const player = await Player.findById(payload.sub);
    if (!player || player.isBanned) {
      return res.status(401).json({ error: 'Player not found or banned.' });
    }

    return res.json({
      token        : signAccessToken(player._id),
      refreshToken : signRefreshToken(player._id),
    });

  } catch (err) {
    next(err);
  }
};


/**
 * POST /api/auth/logout
 */
exports.logout = async (req, res, next) => {
  try {
    await Player.findByIdAndUpdate(req.player._id, { isOnline: false });
    return res.json({ message: 'Logged out successfully.' });
  } catch (err) {
    next(err);
  }
};


/**
 * GET /api/auth/me
 */
exports.getMe = async (req, res, next) => {
  try {
    const player = await Player.findById(req.player._id);
    if (!player) return res.status(404).json({ error: 'Player not found.' });
    return res.json(buildAuthResponse(player));
  } catch (err) {
    next(err);
  }
};


/**
 * OAuth callback — called by Passport after Google/Discord auth.
 * req.user is populated by passport strategy.
 */
exports.oauthCallback = (req, res) => {
  if (!req.user) {
    return res.status(401).json({ error: 'OAuth failed.' });
  }
  const authData = buildAuthResponse(req.user);

  // Redirect to client with tokens in query string (deep link / web redirect)
  const clientUrl = process.env.CLIENT_ORIGIN || 'http://localhost:6007';
  const params    = new URLSearchParams({
    token        : authData.token,
    refreshToken : authData.refreshToken,
  });
  return res.redirect(`${clientUrl}/oauth-success?${params.toString()}`);
};
