/**
 * Global Error Handler Middleware
 *
 * Catches all errors passed via next(err).
 * Returns consistent JSON error shape.
 */

'use strict';

const logger = require('../utils/logger');

/**
 * @param {Error}  err
 * @param {import('express').Request}  req
 * @param {import('express').Response} res
 * @param {import('express').NextFunction} _next
 */
function errorHandler(err, req, res, _next) {
  // Log with full stack in development
  if (process.env.NODE_ENV !== 'production') {
    logger.error(`[${req.method}] ${req.path} → ${err.message}`, { stack: err.stack });
  } else {
    logger.error(`[${req.method}] ${req.path} → ${err.message}`);
  }

  // Mongoose validation error
  if (err.name === 'ValidationError') {
    return res.status(422).json({
      error  : 'Validation failed.',
      details: Object.values(err.errors).map((e) => e.message),
    });
  }

  // Mongoose duplicate key
  if (err.code === 11000) {
    const field = Object.keys(err.keyValue || {})[0] || 'field';
    return res.status(409).json({ error: `${field} already in use.` });
  }

  // JWT errors surfaced manually
  if (err.name === 'JsonWebTokenError') {
    return res.status(401).json({ error: 'Invalid token.' });
  }

  const status  = err.status || err.statusCode || 500;
  const message = status < 500 ? err.message : 'An internal server error occurred.';

  return res.status(status).json({ error: message });
}

module.exports = errorHandler;
