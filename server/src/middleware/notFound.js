/**
 * 404 Not Found Middleware
 */
'use strict';

function notFound(req, res) {
  res.status(404).json({ error: `Route ${req.method} ${req.path} not found.` });
}

module.exports = { notFound };
