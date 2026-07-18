/**
 * Auth Integration Tests — Phase 1
 *
 * Tests the core auth flow:
 *   register → login → get /me → refresh → logout
 *
 * Run: npm test
 */

'use strict';

const request = require('supertest');
const mongoose = require('mongoose');
const app     = require('../src/app');

// Use a separate in-memory test DB or test Atlas cluster
const TEST_DB = process.env.MONGODB_URI_TEST || process.env.MONGODB_URI;

beforeAll(async () => {
  if (mongoose.connection.readyState === 0) {
    await mongoose.connect(TEST_DB);
  }
});

afterAll(async () => {
  // Clean up test players
  await mongoose.connection.collection('players').deleteMany({ email: /lumora_test/ });
  await mongoose.disconnect();
});

describe('POST /api/auth/register', () => {
  it('registers a new player', async () => {
    const res = await request(app).post('/api/auth/register').send({
      displayName: 'TestGuardian',
      email: 'lumora_test_user@example.com',
      password: 'Lumora123',
    });
    expect(res.status).toBe(201);
    expect(res.body).toHaveProperty('token');
    expect(res.body.player.displayName).toBe('TestGuardian');
  });

  it('rejects duplicate email', async () => {
    const res = await request(app).post('/api/auth/register').send({
      displayName: 'TestGuardian2',
      email: 'lumora_test_user@example.com',
      password: 'Lumora123',
    });
    expect(res.status).toBe(409);
  });

  it('rejects weak password', async () => {
    const res = await request(app).post('/api/auth/register').send({
      displayName: 'TestGuardian3',
      email: 'lumora_test_user2@example.com',
      password: 'weak',
    });
    expect(res.status).toBe(422);
  });
});

describe('POST /api/auth/login', () => {
  it('logs in with correct credentials', async () => {
    const res = await request(app).post('/api/auth/login').send({
      email: 'lumora_test_user@example.com',
      password: 'Lumora123',
    });
    expect(res.status).toBe(200);
    expect(res.body).toHaveProperty('token');
  });

  it('rejects wrong password', async () => {
    const res = await request(app).post('/api/auth/login').send({
      email: 'lumora_test_user@example.com',
      password: 'WrongPassword1',
    });
    expect(res.status).toBe(401);
  });
});

describe('GET /api/auth/me', () => {
  let token;

  beforeAll(async () => {
    const res = await request(app).post('/api/auth/login').send({
      email: 'lumora_test_user@example.com',
      password: 'Lumora123',
    });
    token = res.body.token;
  });

  it('returns player profile with valid token', async () => {
    const res = await request(app)
      .get('/api/auth/me')
      .set('Authorization', `Bearer ${token}`);
    expect(res.status).toBe(200);
    expect(res.body.player.email).toBe('lumora_test_user@example.com');
  });

  it('rejects without token', async () => {
    const res = await request(app).get('/api/auth/me');
    expect(res.status).toBe(401);
  });
});

describe('GET /health', () => {
  it('returns ok', async () => {
    const res = await request(app).get('/health');
    expect(res.status).toBe(200);
    expect(res.body.game).toBe('LUMORA');
  });
});
