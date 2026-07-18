/**
 * customizationController.js — Phase 7 Complete Customization API
 */
'use strict';

const Player = require('../database/models/Player');
const logger  = require('../utils/logger');

// ── Get Inventory ─────────────────────────────────────────────────────────────

exports.getInventory = async (req, res, next) => {
  try {
    const player = await Player.findById(req.user.id)
      .select('ownedItems equippedCosmetics')
      .lean();
    if (!player) return res.status(404).json({ error: 'Player not found.' });
    return res.json({
      owned:    player.ownedItems || [],
      equipped: player.equippedCosmetics || {},
    });
  } catch (err) { next(err); }
};

// ── Equip Cosmetic ────────────────────────────────────────────────────────────

exports.equipCosmetic = async (req, res, next) => {
  try {
    const { slot, item_id } = req.body;
    if (!slot || !item_id) {
      return res.status(400).json({ error: 'slot and item_id required.' });
    }

    const player = await Player.findById(req.user.id).lean();
    if (!player) return res.status(404).json({ error: 'Player not found.' });

    // Validate ownership (skip check for free/default items)
    if (!item_id.startsWith('default_') && !(player.ownedItems || []).includes(item_id)) {
      return res.status(403).json({ error: 'You do not own this item.' });
    }

    const updatePath = `equippedCosmetics.${slot}`;
    await Player.findByIdAndUpdate(req.user.id, { [updatePath]: item_id });
    logger.info(`[Customization] Player ${req.user.id} equipped ${item_id} in ${slot}`);
    return res.json({ ok: true, slot, item_id });
  } catch (err) { next(err); }
};

// ── Save Full Loadout ─────────────────────────────────────────────────────────

exports.saveLoadout = async (req, res, next) => {
  try {
    const { equipped } = req.body;
    if (!equipped || typeof equipped !== 'object') {
      return res.status(400).json({ error: 'equipped object required.' });
    }

    const player = await Player.findById(req.user.id).lean();
    if (!player) return res.status(404).json({ error: 'Player not found.' });

    // Validate all items are owned
    const owned = new Set(player.ownedItems || []);
    for (const [slot, itemId] of Object.entries(equipped)) {
      if (!itemId || itemId === '' || itemId.startsWith('default_')) continue;
      if (!owned.has(itemId)) {
        return res.status(403).json({ error: `Item ${itemId} not owned.` });
      }
    }

    await Player.findByIdAndUpdate(req.user.id, { equippedCosmetics: equipped });
    logger.info(`[Customization] Loadout saved for ${req.user.id}`);
    return res.json({ ok: true });
  } catch (err) { next(err); }
};

// ── Update Avatar Data ────────────────────────────────────────────────────────

exports.updateAvatarData = async (req, res, next) => {
  try {
    const { avatar_data } = req.body;
    if (!avatar_data || typeof avatar_data !== 'object') {
      return res.status(400).json({ error: 'avatar_data object required.' });
    }

    // Sanitize: only allow known fields
    const allowed = ['faceShape','eyeShape','eyeColor','eyebrowStyle','hairStyle',
                     'hairColor','skinTone','hasGlasses','facialHair','generatedUrl'];
    const sanitized = {};
    for (const key of allowed) {
      const camelKey = key;
      const snakeKey = key.replace(/([A-Z])/g, '_$1').toLowerCase();
      if (avatar_data[camelKey] !== undefined) sanitized[`avatarData.${camelKey}`] = avatar_data[camelKey];
      else if (avatar_data[snakeKey] !== undefined) sanitized[`avatarData.${camelKey}`] = avatar_data[snakeKey];
    }

    await Player.findByIdAndUpdate(req.user.id, { $set: sanitized });
    return res.json({ ok: true });
  } catch (err) { next(err); }
};

// ── Get Shop Catalogue ────────────────────────────────────────────────────────

exports.getCatalogue = async (req, res, next) => {
  try {
    // In production, serve from a dedicated ItemCatalogue collection.
    // For now, return a curated list of items.
    const items = _buildCatalogue();
    const featured = items.filter(i => i.featured);
    return res.json({ ok: true, featured, catalogue: items });
  } catch (err) { next(err); }
};

// ── Purchase Item ─────────────────────────────────────────────────────────────

exports.purchaseItem = async (req, res, next) => {
  try {
    const { item_id } = req.body;
    if (!item_id) return res.status(400).json({ error: 'item_id required.' });

    const catalogue = _buildCatalogue();
    const item = catalogue.find(i => i.id === item_id);
    if (!item) return res.status(404).json({ error: 'Item not found.' });

    const player = await Player.findById(req.user.id);
    if (!player) return res.status(404).json({ error: 'Player not found.' });

    if ((player.ownedItems || []).includes(item_id)) {
      return res.status(409).json({ error: 'Already owned.' });
    }

    const { price, currency } = item;
    if (currency === 'coins') {
      if (player.coins < price) return res.status(402).json({ error: 'Not enough Coins.' });
      player.coins -= price;
    } else if (currency === 'crystals') {
      if (player.crystals < price) return res.status(402).json({ error: 'Not enough Crystals.' });
      player.crystals -= price;
    }

    player.ownedItems = [...(player.ownedItems || []), item_id];
    await player.save();

    logger.info(`[Shop] Player ${req.user.id} purchased ${item_id}`);
    return res.json({
      ok: true, item_id,
      remaining_coins:    player.coins,
      remaining_crystals: player.crystals,
    });
  } catch (err) { next(err); }
};

// ── Helpers ───────────────────────────────────────────────────────────────────

function _buildCatalogue() {
  return [
    { id:'shadow_outfit',    name:'Shadow Cloak',    category:'Outfit',      rarity:'rare',      slot:'outfit',     free:false, featured:true,  price:800,  currency:'coins',    desc:'Dark fabric woven with shadow energy.' },
    { id:'void_guardian',    name:'Void Walker',     category:'Outfit',      rarity:'legendary', slot:'outfit',     free:false, featured:true,  price:400,  currency:'crystals', desc:'An ancient guardian of the void realm.' },
    { id:'hair_rainbow',     name:'Rainbow Storm',   category:'Hair',        rarity:'legendary', slot:'hair',       free:false, featured:true,  price:600,  currency:'crystals', desc:'Every strand shimmers in rainbow hues.' },
    { id:'aura_fire',        name:'Flame Aura',      category:'Aura',        rarity:'rare',      slot:'aura',       free:false, featured:false, price:700,  currency:'coins',    desc:'Crackling fire dances around you.' },
    { id:'aura_void',        name:'Void Aura',       category:'Aura',        rarity:'epic',      slot:'aura',       free:false, featured:false, price:300,  currency:'crystals', desc:'Dark energy with occasional voids.' },
    { id:'pet_mini_dragon',  name:'Mini Dragon',     category:'Pet',         rarity:'epic',      slot:'pet',        free:false, featured:true,  price:500,  currency:'crystals', desc:'A tiny blue dragon that follows you.' },
    { id:'trail_stars',      name:'Star Trail',      category:'Trail',       rarity:'rare',      slot:'trail',      free:false, featured:false, price:750,  currency:'coins',    desc:'Tiny stars follow your every move.' },
    { id:'trail_fire',       name:'Fire Trail',      category:'Trail',       rarity:'epic',      slot:'trail',      free:false, featured:false, price:250,  currency:'crystals', desc:'Leave a blaze behind you.' },
    { id:'emote_dance',      name:'Victory Dance',   category:'Emote',       rarity:'rare',      slot:'emotes',     free:false, featured:false, price:400,  currency:'coins',    desc:'Break into a celebration dance.' },
    { id:'skin_neon',        name:'Neon Edge',       category:'Weapon Skin', rarity:'rare',      slot:'weapon_skin',free:false, featured:false, price:950,  currency:'coins',    desc:'Electric neon weapon wrap.' },
    { id:'skin_void',        name:'Void Wrap',       category:'Weapon Skin', rarity:'legendary', slot:'weapon_skin',free:false, featured:true,  price:400,  currency:'crystals', desc:'Darkness itself wraps your weapon.' },
    { id:'headphones_cyber', name:'Cyber Headphones',category:'Headwear',    rarity:'rare',      slot:'headwear',   free:false, featured:false, price:700,  currency:'coins',    desc:'Glowing cyan headphones.' },
    { id:'cat_ears',         name:'Cat Ears',        category:'Headwear',    rarity:'common',    slot:'headwear',   free:false, featured:false, price:300,  currency:'coins',    desc:'Soft fuzzy cat ears.' },
    { id:'hair_silver_long', name:'Silver Flow',     category:'Hair',        rarity:'rare',      slot:'hair',       free:false, featured:false, price:600,  currency:'coins',    desc:'Long flowing silver hair.' },
    { id:'pet_fox',          name:'Spirit Fox',      category:'Pet',         rarity:'rare',      slot:'pet',        free:false, featured:false, price:900,  currency:'coins',    desc:'A glowing white fox spirit.' },
    { id:'sakura_outfit',    name:'Sakura Blossom',  category:'Outfit',      rarity:'epic',      slot:'outfit',     free:false, featured:false, price:1200, currency:'coins',    desc:'Pink and white petals adorn every seam.' },
  ];
}
