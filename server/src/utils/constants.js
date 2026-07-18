/**
 * constants.js — Server-side game constants mirroring LumoraConstants.gd
 *
 * Used by progressionController, gameSessionHandler, and other server modules.
 */
'use strict';

module.exports = {
  // Progression
  XP_KILL:      50,
  XP_WIN:       150,
  XP_LOSS:      60,
  XP_OBJECTIVE: 75,
  COINS_WIN:    100,
  COINS_LOSS:   40,

  // Match
  DEFAULT_MAX_HEALTH:  100.0,
  RESPAWN_DURATION:    3.0,
  MAX_PLAYERS:         8,
  MATCH_DURATION:      600.0,   // seconds

  // Network
  SERVER_TICK_RATE:    60,
  CLIENT_SEND_RATE:    20,
  MAX_PING_MS:         300,
};
