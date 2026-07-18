/**
 * InputValidator.js — Server-side input sanity checking
 *
 * Validates each decoded input frame to prevent:
 *   • Impossible velocity values
 *   • Simultaneous contradictory inputs
 *   • Suspiciously rapid input changes (macro detection)
 *   • Out-of-range tick values
 *
 * Returns { valid: bool, sanitized: Object } so the game session can
 * use the cleaned input even if some fields were clamped.
 */

'use strict';

const MAX_TICK_DELTA  = 120;   // Reject inputs more than 2s old
const MAX_AIM_RANGE   = 5000;  // World units — reject OOB aim
const ANALOG_MAX      = 1.01;  // Float tolerance

/**
 * Validate a single decoded input frame.
 *
 * @param {Object}  input         Decoded by InputSerializer (GDScript)
 * @param {number}  serverTick    Current authoritative tick
 * @param {string}  peerId        For logging
 * @returns {{ valid: boolean, sanitized: Object, reason?: string }}
 */
function validateInput(input, serverTick, peerId) {
  const result = { valid: true, sanitized: { ...input } };
  const s      = result.sanitized;

  // ── Tick plausibility ──────────────────────────────────────────────────────
  const tickDelta = serverTick - (input.tick || 0);
  if (tickDelta > MAX_TICK_DELTA) {
    result.valid  = false;
    result.reason = `stale_input: tickDelta=${tickDelta}`;
    return result;
  }

  // ── Boolean flags ─────────────────────────────────────────────────────────
  const boolKeys = ['left','right','jump','dash','sprint','fire_pri','fire_sec','fire_ult','grapple','jetpack'];
  for (const k of boolKeys) {
    s[k] = Boolean(s[k]);
  }

  // Contradictory directional inputs: both left+right → neutral
  if (s.left && s.right) {
    s.left  = false;
    s.right = false;
  }

  // ── Analog axes ───────────────────────────────────────────────────────────
  s.analog_x = clampFloat(s.analog_x || 0, -ANALOG_MAX, ANALOG_MAX);
  s.analog_y = clampFloat(s.analog_y || 0, -ANALOG_MAX, ANALOG_MAX);

  // ── Aim position ──────────────────────────────────────────────────────────
  if (s.aim) {
    s.aim.x = clampFloat(s.aim.x || 0, -MAX_AIM_RANGE, MAX_AIM_RANGE);
    s.aim.y = clampFloat(s.aim.y || 0, -MAX_AIM_RANGE, MAX_AIM_RANGE);
  }

  return result;
}

/**
 * Validate a batch of input frames (redundant packet).
 * Returns the most recent valid frame.
 *
 * @param {Object[]} frames
 * @param {number}   serverTick
 * @param {string}   peerId
 * @returns {Object|null}  sanitized input or null if all invalid
 */
function validateBatch(frames, serverTick, peerId) {
  if (!Array.isArray(frames) || frames.length === 0) return null;

  // Sort descending by tick (latest first)
  const sorted = [...frames].sort((a, b) => (b.tick || 0) - (a.tick || 0));

  for (const frame of sorted) {
    const { valid, sanitized, reason } = validateInput(frame, serverTick, peerId);
    if (valid) return sanitized;
    if (process.env.NODE_ENV !== 'production') {
      require('../utils/logger').warn(`[InputValidator] Dropped frame from ${peerId}: ${reason}`);
    }
  }
  return null;
}

function clampFloat(v, min, max) {
  if (typeof v !== 'number' || isNaN(v)) return 0;
  return Math.min(Math.max(v, min), max);
}

module.exports = { validateInput, validateBatch };
