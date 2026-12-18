require('./env');
const express = require('express');
const cors = require('cors');
const path = require('path');
const fs = require('fs');
const db = require('./db');
const mongo = require('./mongo');
const { ApiError } = require('./util');

const app = express();
app.disable('x-powered-by');
const origins = (process.env.CORS_ORIGINS || '').split(',').map((s) => s.trim()).filter(Boolean);
app.use(cors({ origin: origins.length ? origins : true }));
app.use(express.json({ limit: '5mb' }));
app.use((_req, res, next) => { res.setHeader('X-Content-Type-Options', 'nosniff'); next(); });

db.get(); // muat / buat database

app.get('/api/health', async (_req, res) => {
  let mongoStatus = 'disabled';
  if (mongo.isConfigured()) {
    try {
      await mongo.ping();
      mongoStatus = 'connected';
    } catch (err) {
      mongoStatus = 'error: ' + err.message;
    }
  }
  res.json({ ok: true, time: new Date().toISOString(), mongo: mongoStatus });
});
app.use('/api/auth', require('./routes/auth'));
app.use('/api', require('./routes/content'));
app.use('/api', require('./routes/infaq'));
app.use('/api', require('./routes/shop'));
app.use('/admin/api', require('./routes/admin'));
app.use('/admin', express.static(path.join(__dirname, '..', 'admin')));
app.get('/admin/*', (_req, res) => res.sendFile(path.join(__dirname, '..', 'admin', 'index.html')));
app.get('/privacy-policy', (_req, res) => res.sendFile(path.join(__dirname, '..', 'public', 'privacy-policy.html')));

const dataDir = path.dirname(process.env.DB_FILE || path.join(__dirname, '..', 'data', 'db.json'));
app.use('/uploads', express.static(path.join(dataDir, 'uploads'), { maxAge: '7d' }));

app.use('/api', (_req, _res, next) => next(new ApiError(404, 'Endpoint tidak ditemukan', 'NOT_FOUND')));

// Arahkan root ke panel admin (backend hanya melayani /api, /uploads, dan /admin)
app.get('/', (_req, res) => res.redirect('/admin/'));

// eslint-disable-next-line no-unused-vars
app.use((err, _req, res, _next) => {
  if (err instanceof ApiError) return res.status(err.status).json({ error: err.message, code: err.code });
  if (err && err.type === 'entity.parse.failed') return res.status(400).json({ error: 'JSON tidak valid', code: 'VALIDATION' });
  if (err && err.type === 'entity.too.large') return res.status(413).json({ error: 'Data terlalu besar', code: 'TOO_LARGE' });
  console.error(err);
  res.status(500).json({ error: 'Terjadi kesalahan pada server', code: 'SERVER' });
});

const PORT = process.env.PORT || 3000;
if (require.main === module) {
  db.init()
    .then(() => {
      if (mongo.isConfigured()) console.log('Database dimuat dan tersinkron dengan MongoDB.');
    })
    .catch((err) => {
      console.error('Peringatan: gagal konek ke MongoDB saat startup, memakai db.json lokal:', err.message);
    })
    .finally(() => {
      app.listen(PORT, () => console.log(`API Masjid Saifillah berjalan di http://localhost:${PORT}`));
    });
}
module.exports = app;
