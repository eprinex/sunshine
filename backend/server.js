require('dotenv').config();
const express = require('express');
const cors = require('cors');

// init db (creates tables if not exists)
require('./db');

const app = express();
const PORT = process.env.PORT || 8081;
const ORIGIN = process.env.CORS_ORIGIN || '*';

app.use(cors({ origin: ORIGIN === '*' ? true : ORIGIN, credentials: true }));
app.use(express.json());

app.get('/health', (req, res) => {
  res.json({ status: 'ok' });
});

app.use('/auth', require('./routes/auth'));

// 404
app.use((req, res) => res.status(404).json({ error: 'Not found' }));

// error handler
// eslint-disable-next-line no-unused-vars
app.use((err, req, res, next) => {
  console.error(err);
  res.status(err.status || 500).json({ error: err.message || 'Server error' });
});

app.listen(PORT, () => {
  console.log(`API listening on :${PORT}`);
});
