/**
 * Matchmaking Service Unit Tests
 */
'use strict';

const service = require('../src/matchmaking/matchmakingService');

afterEach(() => {
  // Drain all queues after each test
  for (const [_, queue] of service._queues) {
    queue.length = 0;
  }
});

describe('MatchmakingService.enqueue', () => {
  it('enqueues a player successfully', () => {
    const result = service.enqueue('player1', 'DUEL', 1000);
    expect(result.queued).toBe(true);
    expect(result.queueId).toBeTruthy();
  });

  it('prevents duplicate enqueue', () => {
    service.enqueue('player2', 'DUEL', 1000);
    const result2 = service.enqueue('player2', 'DUEL', 1000);
    expect(result2.queued).toBe(false);
  });

  it('rejects unknown mode', () => {
    const result = service.enqueue('player3', 'UNKNOWN_MODE', 0);
    expect(result.queued).toBe(false);
    expect(result.error).toContain('Unknown mode');
  });
});

describe('MatchmakingService.dequeue', () => {
  it('removes a queued player', () => {
    service.enqueue('player4', 'FREE_FOR_ALL', 0);
    const removed = service.dequeue('player4');
    expect(removed).toBe(true);
    expect(service.isQueued('player4')).toBe(false);
  });

  it('returns false if player not in queue', () => {
    expect(service.dequeue('nonexistent')).toBe(false);
  });
});

describe('MatchmakingService.calculateNewElo', () => {
  it('increases ELO on win against equal opponent', () => {
    const newElo = service.calculateNewElo(1000, 1000, 1);
    expect(newElo).toBeGreaterThan(1000);
  });

  it('decreases ELO on loss against equal opponent', () => {
    const newElo = service.calculateNewElo(1000, 1000, 0);
    expect(newElo).toBeLessThan(1000);
  });

  it('awards less ELO for beating a weaker opponent', () => {
    const vsWeak  = service.calculateNewElo(1000, 700, 1);
    const vsEqual = service.calculateNewElo(1000, 1000, 1);
    expect(vsWeak).toBeLessThan(vsEqual);
  });
});
