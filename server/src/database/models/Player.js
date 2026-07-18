/**
 * Player Model — MongoDB Schema
 *
 * Core document stored per registered player.
 * Passwords are hashed; OAuth accounts have no password.
 */

'use strict';

const { mongoose } = require('./connection');
const bcrypt        = require('bcryptjs');

const SALT_ROUNDS = 12;

// ── Sub-schemas ───────────────────────────────────────────────────────────────

const AvatarDataSchema = new mongoose.Schema({
  faceShape    : { type: String, default: 'default' },
  eyeShape     : { type: String, default: 'default' },
  eyeColor     : { type: String, default: 'blue'    },
  eyebrowStyle : { type: String, default: 'default' },
  hairStyle    : { type: String, default: 'short_spiky' },
  hairColor    : { type: String, default: 'black'   },
  skinTone     : { type: String, default: 'medium'  },
  hasGlasses   : { type: Boolean, default: false    },
  facialHair   : { type: String, default: 'none'    },
  generatedUrl : { type: String, default: ''        },  // AI-generated avatar URL
}, { _id: false });

const EquippedCosmeticsSchema = new mongoose.Schema({
  outfit      : { type: String, default: 'default_outfit' },
  jacket      : { type: String, default: '' },
  pants       : { type: String, default: 'default_pants'  },
  shoes       : { type: String, default: 'default_shoes'  },
  gloves      : { type: String, default: '' },
  mask        : { type: String, default: '' },
  scarf       : { type: String, default: '' },
  headphones  : { type: String, default: '' },
  backpack    : { type: String, default: '' },
  wings       : { type: String, default: '' },
  aura        : { type: String, default: 'default_aura'   },
  weaponSkin  : { type: String, default: 'default'        },
  trail       : { type: String, default: '' },
  pet         : { type: String, default: '' },
  victoryAnim : { type: String, default: 'default_victory' },
  emotes      : [{ type: String }],
}, { _id: false });

const StatsSchema = new mongoose.Schema({
  kills       : { type: Number, default: 0 },
  deaths      : { type: Number, default: 0 },
  wins        : { type: Number, default: 0 },
  losses      : { type: Number, default: 0 },
  matches     : { type: Number, default: 0 },
  kdRatio     : { type: Number, default: 0.0 },
  winRate     : { type: Number, default: 0.0 },
  rankPoints  : { type: Number, default: 0 },
  rankTier    : { type: String, default: 'Unranked' },
}, { _id: false });

// ── Main Player Schema ────────────────────────────────────────────────────────

const PlayerSchema = new mongoose.Schema({
  // Identity
  displayName   : { type: String, required: true, trim: true, maxlength: 24 },
  email         : { type: String, required: true, unique: true, lowercase: true, trim: true },
  passwordHash  : { type: String, default: null },  // null for OAuth-only accounts

  // OAuth
  googleId      : { type: String, default: null, index: true, sparse: true },
  discordId     : { type: String, default: null, index: true, sparse: true },

  // Avatar & Customization
  avatarData          : { type: AvatarDataSchema,          default: () => ({}) },
  equippedCosmetics   : { type: EquippedCosmeticsSchema,   default: () => ({}) },
  ownedItems          : [{ type: String }],   // item IDs from shop/battle pass

  // Progression
  level             : { type: Number, default: 1, min: 1, max: 100 },
  xp                : { type: Number, default: 0, min: 0 },
  xpToNextLevel     : { type: Number, default: 1000 },
  coins             : { type: Number, default: 200, min: 0 },   // starter coins
  crystals          : { type: Number, default: 0, min: 0 },
  battlePassTier    : { type: Number, default: 0 },
  battlePassActive  : { type: Boolean, default: false },
  battlePassExpiry  : { type: Date, default: null },

  // Social
  title         : { type: String, default: 'Rookie' },
  profileBanner : { type: String, default: 'default' },
  friends                : [{ type: mongoose.Schema.Types.ObjectId, ref: 'Player' }],
  pendingFriendRequests  : [{ type: mongoose.Schema.Types.ObjectId, ref: 'Player' }],
  guildId       : { type: mongoose.Schema.Types.ObjectId, ref: 'Guild', default: null },
  isOnline      : { type: Boolean, default: false },

  // Stats
  stats : { type: StatsSchema, default: () => ({}) },

  // Account
  isVerified    : { type: Boolean, default: false },
  isBanned      : { type: Boolean, default: false },
  banReason     : { type: String, default: '' },
  lastLoginAt   : { type: Date, default: Date.now },

}, {
  timestamps: true,
  toJSON: { virtuals: true },
  toObject: { virtuals: true },
});

// ── Indexes ───────────────────────────────────────────────────────────────────

PlayerSchema.index({ displayName: 'text' });
PlayerSchema.index({ 'stats.rankPoints': -1 });

// ── Pre-save: hash password ────────────────────────────────────────────────────

PlayerSchema.pre('save', async function () {
  if (!this.isModified('passwordHash') || !this.passwordHash) return;
  this.passwordHash = await bcrypt.hash(this.passwordHash, SALT_ROUNDS);
});

// ── Methods ───────────────────────────────────────────────────────────────────

PlayerSchema.methods.comparePassword = async function (candidatePassword) {
  if (!this.passwordHash) return false;
  return bcrypt.compare(candidatePassword, this.passwordHash);
};

PlayerSchema.methods.toPublicJSON = function () {
  return {
    id              : this._id,
    displayName     : this.displayName,
    title           : this.title,
    level           : this.level,
    profileBanner   : this.profileBanner,
    avatarData      : this.avatarData,
    equippedCosmetics: this.equippedCosmetics,
    stats           : this.stats,
    isOnline        : this.isOnline,
  };
};

// Recalculate derived stats
PlayerSchema.methods.recalculateStats = function () {
  const s = this.stats;
  s.kdRatio  = s.deaths > 0 ? parseFloat((s.kills / s.deaths).toFixed(2)) : s.kills;
  s.winRate  = s.matches > 0 ? parseFloat(((s.wins / s.matches) * 100).toFixed(1)) : 0.0;
};

module.exports = mongoose.model('Player', PlayerSchema);
