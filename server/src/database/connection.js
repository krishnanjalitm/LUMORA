/**
 * MongoDB Connection Manager
 *
 * Connects to MongoDB Atlas with retry logic.
 * Exports a singleton mongoose instance shared by all models.
 */

'use strict';

const mongoose = require('mongoose');
const logger   = require('../utils/logger');

const MAX_RETRIES   = 5;
const RETRY_DELAY   = 3000;  // ms

/**
 * Connect to MongoDB with exponential-like retry.
 */
async function connectDB() {
  let attempts = 0;

  while (attempts < MAX_RETRIES) {
    try {
      await mongoose.connect(process.env.MONGODB_URI, {
        serverSelectionTimeoutMS: 5000,
        socketTimeoutMS:          45000,
      });
      logger.info('MongoDB connected successfully.');
      _attachEventListeners();
      return;
    } catch (err) {
      attempts++;
      logger.error(`MongoDB connection attempt ${attempts}/${MAX_RETRIES} failed: ${err.message}`);
      if (attempts >= MAX_RETRIES) {
        throw new Error('MongoDB connection failed after max retries.');
      }
      await _sleep(RETRY_DELAY * attempts);
    }
  }
}

function _attachEventListeners() {
  mongoose.connection.on('disconnected', () => {
    logger.warn('MongoDB disconnected. Attempting reconnect...');
  });
  mongoose.connection.on('reconnected', () => {
    logger.info('MongoDB reconnected.');
  });
  mongoose.connection.on('error', (err) => {
    logger.error('MongoDB connection error:', err);
  });
}

function _sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

module.exports = { connectDB, mongoose };
