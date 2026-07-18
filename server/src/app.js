/**
 * Express Application — Middleware Stack & Route Mounting
 *
 * Middleware order matters:
 *   security → compression → cors → body-parser → logging → routes → error
 */

'use strict';

const express       = require('express');
const helmet        = require('helmet');
const compression   = require('compression');
const cors          = require('cors');
const morgan        = require('morgan');
const rateLimit     = require('express-rate-limit');

const authRoutes        = require('./auth/authRoutes');
const progressionRoutes = require('./progression/progressionRoutes');
const lobbyRoutes       = require('./lobby/lobbyRoutes');
const matchmakingRoutes = require('./matchmaking/matchmakingRoutes');
const customizationRoutes = require('./customization/customizationRoutes');
const aiRoutes          = require('./ai/aiRoutes');
const socialRoutes      = require('./social/socialRoutes');
const errorHandler      = require('./middleware/errorHandler');
const { notFound }      = require('./middleware/notFound');

const app = express();

// ── Security ──────────────────────────────────────────────────────────────────
app.use(helmet({
  contentSecurityPolicy: false,  // Managed by client / CDN
  crossOriginEmbedderPolicy: false,
}));

// ── Compression ───────────────────────────────────────────────────────────────
app.use(compression());

// ── CORS ──────────────────────────────────────────────────────────────────────
app.use(cors({
  origin: process.env.CLIENT_ORIGIN || 'http://localhost:6007',
  credentials: true,
  methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
}));

// ── Body Parsers ──────────────────────────────────────────────────────────────
app.use(express.json({ limit: '10mb' }));        // JSON body (avatar upload base64)
app.use(express.urlencoded({ extended: true }));

// ── Request Logging ───────────────────────────────────────────────────────────
if (process.env.NODE_ENV !== 'test') {
  app.use(morgan('combined'));
}

// ── Global Rate Limiting ──────────────────────────────────────────────────────
app.use('/api', rateLimit({
  windowMs : parseInt(process.env.RATE_LIMIT_WINDOW_MS, 10) || 15 * 60 * 1000,
  max      : parseInt(process.env.RATE_LIMIT_MAX, 10)       || 100,
  standardHeaders: true,
  legacyHeaders:   false,
  message: { error: 'Too many requests. Please slow down.' },
}));

// ── Health Check ──────────────────────────────────────────────────────────────
app.get('/health', (_req, res) => {
  res.json({ status: 'ok', game: 'LUMORA', version: '0.5.0', ts: Date.now() });
});

// ── API Routes ────────────────────────────────────────────────────────────────
app.use('/api/auth',          authRoutes);
app.use('/api/progression',   progressionRoutes);
app.use('/api/lobby',         lobbyRoutes);
app.use('/api/matchmaking',   matchmakingRoutes);
app.use('/api/customization', customizationRoutes);
app.use('/api/ai',            aiRoutes);
app.use('/api/social',        socialRoutes);

// ── 404 & Error Handlers ──────────────────────────────────────────────────────
app.use(notFound);
app.use(errorHandler);

module.exports = app;
