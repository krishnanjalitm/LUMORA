/**
 * Auth Routes — Register, Login, Google OAuth, Discord OAuth, Refresh, Logout
 *
 * All auth endpoints live under /api/auth
 */

'use strict';

const express     = require('express');
const { body }    = require('express-validator');
const rateLimit   = require('express-rate-limit');
const passport    = require('passport');

const authController = require('./authController');
const { authGuard }  = require('../middleware/authGuard');

const router = express.Router();

// Stricter rate limit for auth endpoints
const authLimiter = rateLimit({
  windowMs : 15 * 60 * 1000,  // 15 min
  max      : parseInt(process.env.AUTH_RATE_LIMIT_MAX, 10) || 10,
  message  : { error: 'Too many auth attempts. Please wait.' },
});

// ── Email / Password ──────────────────────────────────────────────────────────

/**
 * POST /api/auth/register
 * Body: { displayName, email, password }
 */
router.post('/register', authLimiter, [
  body('displayName')
    .trim()
    .isLength({ min: 3, max: 24 })
    .withMessage('Display name must be 3–24 characters.'),
  body('email')
    .isEmail()
    .normalizeEmail()
    .withMessage('Valid email required.'),
  body('password')
    .isLength({ min: 8 })
    .withMessage('Password must be at least 8 characters.')
    .matches(/[A-Z]/).withMessage('Password must contain at least one uppercase letter.')
    .matches(/[0-9]/).withMessage('Password must contain at least one number.'),
], authController.register);


/**
 * POST /api/auth/login
 * Body: { email, password }
 */
router.post('/login', authLimiter, [
  body('email').isEmail().normalizeEmail(),
  body('password').notEmpty(),
], authController.login);


/**
 * POST /api/auth/refresh
 * Body: { refreshToken }
 */
router.post('/refresh', authController.refreshToken);


/**
 * POST /api/auth/logout
 * Requires: Bearer token
 */
router.post('/logout', authGuard, authController.logout);


/**
 * GET /api/auth/me
 * Returns the authenticated player's full profile.
 */
router.get('/me', authGuard, authController.getMe);

// ── Google OAuth ──────────────────────────────────────────────────────────────

router.get('/google',
  passport.authenticate('google', { scope: ['profile', 'email'], session: false })
);

router.get('/google/callback',
  passport.authenticate('google', { session: false, failureRedirect: '/api/auth/oauth-fail' }),
  authController.oauthCallback
);

// ── Discord OAuth ─────────────────────────────────────────────────────────────

router.get('/discord',
  passport.authenticate('discord', { session: false })
);

router.get('/discord/callback',
  passport.authenticate('discord', { session: false, failureRedirect: '/api/auth/oauth-fail' }),
  authController.oauthCallback
);

// ── OAuth failure fallback ────────────────────────────────────────────────────

router.get('/oauth-fail', (_req, res) => {
  res.status(401).json({ error: 'OAuth authentication failed.' });
});

module.exports = router;
