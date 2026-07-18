/**
 * authGuard Middleware — JWT Verification
 *
 * Attaches req.player (full Player document) on successful verification.
 * Returns 401 on missing / invalid / expired tokens.
 */

'use strict';

const jwt    = require('jsonwebtoken');
const Player = require('../database/models/Player');

/**
 * @param {import('express').Request}  req
 * @param {import('express').Response} res
 * @param {import('express').NextFunction} next
 */
async function authGuard(req, res, next) {
  try {
    const header = req.headers.authorization || '';
    if (!header.startsWith('Bearer ')) {
      return res.status(401).json({ error: 'No token provided.' });
    }

    const token = header.slice(7);
    let payload;

    try {
      payload = jwt.verify(token, process.env.JWT_SECRET);
    } catch (err) {
      const message = err.name === 'TokenExpiredError'
        ? 'Token expired.'
        : 'Invalid token.';
      return res.status(401).json({ error: message });
    }

    if (payload.type !== 'access') {
      return res.status(401).json({ error: 'Wrong token type.' });
    }

    const player = await Player.findById(payload.sub).lean(false);
    if (!player) {
      return res.status(401).json({ error: 'Player not found.' });
    }

    if (player.isBanned) {
      return res.status(403).json({ error: `Account suspended: ${player.banReason}` });
    }

    req.player = player;
    return next();

  } catch (err) {
    return next(err);
  }
}

/**
 * Soft auth — attaches req.player if token present, but never blocks.
 * Use for endpoints that behave differently for authenticated users.
 */
async function optionalAuth(req, _res, next) {
  try {
    const header = req.headers.authorization || '';
    if (!header.startsWith('Bearer ')) return next();

    const token = header.slice(7);
    const payload = jwt.verify(token, process.env.JWT_SECRET);
    if (payload.type === 'access') {
      req.player = await Player.findById(payload.sub).lean(false);
    }
  } catch {
    // Token invalid — continue without player
  }
  return next();
}

module.exports = { authGuard, optionalAuth };
