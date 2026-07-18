/**
 * Winston Logger — Structured Logging for LUMORA Server
 *
 * Transports:
 *   • Console (always)
 *   • Rotating file for production (logs/lumora-YYYY-MM-DD.log)
 */

'use strict';

const { createLogger, format, transports } = require('winston');
require('winston-daily-rotate-file');

const { combine, timestamp, colorize, printf, json, errors } = format;

const devFormat = combine(
  colorize({ all: true }),
  timestamp({ format: 'HH:mm:ss' }),
  errors({ stack: true }),
  printf(({ level, message, timestamp: ts, stack }) =>
    stack ? `[${ts}] ${level}: ${message}\n${stack}` : `[${ts}] ${level}: ${message}`
  )
);

const prodFormat = combine(
  timestamp(),
  errors({ stack: true }),
  json()
);

const isDev = process.env.NODE_ENV !== 'production';

const logger = createLogger({
  level: isDev ? 'debug' : 'info',
  format: isDev ? devFormat : prodFormat,
  transports: [
    new transports.Console(),
    ...(isDev ? [] : [
      new transports.DailyRotateFile({
        filename   : 'logs/lumora-%DATE%.log',
        datePattern: 'YYYY-MM-DD',
        maxSize    : '20m',
        maxFiles   : '14d',
        zippedArchive: true,
      }),
    ]),
  ],
});

module.exports = logger;
