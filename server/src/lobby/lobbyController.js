/**
 * Lobby Controller
 */
'use strict';

const { validationResult } = require('express-validator');
const lobbyService = require('./lobbyService');

exports.create = (req, res) => {
  const errors = validationResult(req);
  if (!errors.isEmpty()) return res.status(422).json({ errors: errors.array() });

  const { mode, isPrivate = false } = req.body;
  const lobby = lobbyService.create(String(req.player._id), mode, isPrivate);
  return res.status(201).json(lobby);
};

exports.join = (req, res) => {
  const errors = validationResult(req);
  if (!errors.isEmpty()) return res.status(422).json({ errors: errors.array() });

  const result = lobbyService.join(String(req.player._id), req.body.code);
  if (!result.success) return res.status(400).json({ error: result.error });
  return res.json(result.lobby);
};

exports.leave = (req, res) => {
  lobbyService.leave(String(req.player._id));
  return res.json({ message: 'Left lobby.' });
};

exports.list = (_req, res) => {
  return res.json(lobbyService.listPublicLobbies());
};

exports.getLobby = (req, res) => {
  const lobby = lobbyService.getLobby(req.params.lobbyId);
  if (!lobby) return res.status(404).json({ error: 'Lobby not found.' });
  return res.json(lobby);
};

exports.setReady = (req, res) => {
  const { lobbyId } = req.params;
  const isReady = req.body.isReady !== false;
  const ok = lobbyService.setReady(String(req.player._id), lobbyId, isReady);
  if (!ok) return res.status(400).json({ error: 'Could not update ready state.' });
  return res.json({ isReady });
};
