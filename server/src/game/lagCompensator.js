/**
 * lagCompensator.js — Server-side Hit Registration with Lag Compensation
 *
 * When a client fires a projectile and it hits, the server receives:
 *   { shooterId, targetId, tick, position, direction }
 *
 * Because of network latency the client sees the past state of the target.
 * We must rewind the target's hitbox to the tick at which the client fired
 * and check for overlap there.
 *
 * History buffer: circular array of per-player AABB snapshots, 64 ticks deep.
 * Each tick the authoritative GameSession records positions to this buffer.
 *
 * Latency limit: compensation capped at LAG_COMP_MAX_TICKS.
 */

'use strict';

const BUFFER_SIZE       = 64;    // Must be power of 2
const LAG_COMP_MAX_TICKS = 30;   // ~500ms at 60Hz — don't rewind further

/**
 * @typedef {{ x: number, y: number, w: number, h: number }} AABB
 * @typedef {{ tick: number, aabb: AABB }} PositionRecord
 */

class LagCompensator {
  constructor() {
    /** @type {Map<number, PositionRecord[]>} peerId → circular history */
    this._history = new Map();
    this._currentTick = 0;
  }

  /**
   * Record a player's AABB at the current authoritative tick.
   * Called by GameSession each physics frame.
   *
   * @param {number} peerId
   * @param {{ x: number, y: number }} pos  centre position
   * @param {{ w: number, h: number }} size
   */
  record(peerId, pos, size) {
    if (!this._history.has(peerId)) {
      this._history.set(peerId, new Array(BUFFER_SIZE).fill(null));
    }
    const buf = this._history.get(peerId);
    buf[this._currentTick % BUFFER_SIZE] = {
      tick: this._currentTick,
      aabb: {
        x: pos.x - size.w / 2,
        y: pos.y - size.h / 2,
        w: size.w,
        h: size.h,
      },
    };
  }

  /**
   * Advance the compensator tick (call once per authoritative game tick).
   */
  advanceTick() {
    this._currentTick++;
  }

  /**
   * Check whether a projectile fired at `firedAtTick` would have hit `targetId`.
   *
   * @param {number} targetId      Peer to check
   * @param {number} firedAtTick   Client tick when shot was taken
   * @param {{ x: number, y: number }} impactPos  World position of impact
   * @returns {boolean}
   */
  checkHit(targetId, firedAtTick, impactPos) {
    const buf = this._history.get(targetId);
    if (!buf) return false;

    // Clamp how far back we rewind
    const rewindTick = Math.max(
      firedAtTick,
      this._currentTick - LAG_COMP_MAX_TICKS
    );

    const record = buf[rewindTick % BUFFER_SIZE];
    if (!record || record.tick !== rewindTick) return false;

    return pointInAABB(impactPos, record.aabb);
  }

  /**
   * Check a line segment (projectile path) against a target's rewound hitbox.
   *
   * @param {number} targetId
   * @param {number} firedAtTick
   * @param {{ x: number, y: number }} from
   * @param {{ x: number, y: number }} to
   * @returns {boolean}
   */
  checkLineSeg(targetId, firedAtTick, from, to) {
    const buf = this._history.get(targetId);
    if (!buf) return false;

    const rewindTick = Math.max(firedAtTick, this._currentTick - LAG_COMP_MAX_TICKS);
    const record = buf[rewindTick % BUFFER_SIZE];
    if (!record || record.tick !== rewindTick) return false;

    return lineIntersectsAABB(from, to, record.aabb);
  }

  /** Remove history for a player (left match / disconnected). */
  remove(peerId) {
    this._history.delete(peerId);
  }
}

// ── Geometry Helpers ─────────────────────────────────────────────────────────

function pointInAABB(p, aabb) {
  return (
    p.x >= aabb.x && p.x <= aabb.x + aabb.w &&
    p.y >= aabb.y && p.y <= aabb.y + aabb.h
  );
}

/**
 * Liang-Barsky line-AABB intersection test.
 */
function lineIntersectsAABB(p1, p2, aabb) {
  const dx = p2.x - p1.x;
  const dy = p2.y - p1.y;
  let   tMin = 0, tMax = 1;

  const tests = [
    [-dx, p1.x - aabb.x],
    [ dx, aabb.x + aabb.w - p1.x],
    [-dy, p1.y - aabb.y],
    [ dy, aabb.y + aabb.h - p1.y],
  ];

  for (const [p, q] of tests) {
    if (p === 0) {
      if (q < 0) return false;
    } else {
      const t = q / p;
      if (p < 0) tMin = Math.max(tMin, t);
      else       tMax = Math.min(tMax, t);
      if (tMin > tMax) return false;
    }
  }
  return true;
}

module.exports = new LagCompensator();
