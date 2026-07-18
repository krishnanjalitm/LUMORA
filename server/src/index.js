/**
 * LUMORA Game Server — Entry Point
 *
 * Boots the Express HTTP server, Socket.IO WebSocket server,
 * and connects to MongoDB Atlas.
 *
 * Architecture:
 *   HTTP  → Express (REST API: auth, progression, shop, profile)
 *   WS    → Socket.IO (real-time: lobby, matchmaking, in-game events)
 */

'use strict';

require('dotenv').config();

const http          = require('http');
const app           = require('./app');
const { connectDB } = require('./database/connection');
const { initSocketServer } = require('./game/socketServer');
const logger        = require('./utils/logger');

const PORT = parseInt(process.env.PORT, 10) || 3000;

async function bootstrap() {
  // 1. Connect to MongoDB
  await connectDB();

  // 2. Create HTTP server wrapping Express
  const server = http.createServer(app);

  // 3. Attach Socket.IO
  initSocketServer(server);

  // 4. Listen
  server.listen(PORT, () => {
    logger.info(`LUMORA server running on port ${PORT} [${process.env.NODE_ENV}]`);
  });

  // 5. Graceful shutdown
  process.on('SIGTERM', () => gracefulShutdown(server));
  process.on('SIGINT',  () => gracefulShutdown(server));
}

function gracefulShutdown(server) {
  logger.info('Shutting down LUMORA server gracefully...');
  server.close(() => {
    logger.info('HTTP server closed.');
    process.exit(0);
  });

  // Force exit after 10 s if connections don't close
  setTimeout(() => {
    logger.error('Forced shutdown after timeout.');
    process.exit(1);
  }, 10_000);
}

bootstrap().catch((err) => {
  logger.error('Failed to start server:', err);
  process.exit(1);
});
