const express = require('express');
const router = express.Router();
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { get, run } = require('../db');
const { authRequired } = require('../utils/middleware');

function signToken(payload) {
  return jwt.sign(payload, process.env.JWT_SECRET, { expiresIn: '7d' });
}

router.post('/register', async (req, res, next) => {
  try {
    const { email, password, name } = req.body || {};
    if (!email || !password) return res.status(400).json({ error: 'email and password are required' });

    const existing = await get('SELECT id FROM users WHERE email = ?', [email.trim().toLowerCase()]);
    if (existing) return res.status(409).json({ error: 'email_in_use' });

    const hash = await bcrypt.hash(password, 10);
    const result = await run('INSERT INTO users (email, password_hash, name) VALUES (?,?,?)', [email.trim().toLowerCase(), hash, name || null]);

    const user = { id: result.id, email: email.trim().toLowerCase(), name: name || null };
    const token = signToken({ sub: user.id });
    res.status(201).json({ user, token });
  } catch (err) {
    next(err);
  }
});

router.post('/login', async (req, res, next) => {
  try {
    const { email, password } = req.body || {};
    if (!email || !password) return res.status(400).json({ error: 'email and password are required' });

    const row = await get('SELECT * FROM users WHERE email = ?', [email.trim().toLowerCase()]);
    if (!row) return res.status(401).json({ error: 'invalid_credentials' });

    const ok = await bcrypt.compare(password, row.password_hash);
    if (!ok) return res.status(401).json({ error: 'invalid_credentials' });

    const user = { id: row.id, email: row.email, name: row.name };
    const token = signToken({ sub: user.id });
    res.json({ user, token });
  } catch (err) {
    next(err);
  }
});

router.get('/me', authRequired, async (req, res, next) => {
  try {
    const row = await get('SELECT id, email, name, created_at FROM users WHERE id = ?', [req.userId]);
    if (!row) return res.status(404).json({ error: 'user_not_found' });
    res.json({ user: row });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
