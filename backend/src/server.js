const express = require('express');
const cors = require('cors');
const path = require('path');
const fs = require('fs');
const db = require('./db');
const { ApiError } = require('./util');

const app = express();
app.disable('x-powered-by');
const origins = (process.env.CORS_ORIGINS || '').split(',').map((s) => s.trim()).filter(Boolean);
app.use(cors({ origin: origins.length ? origins : true }));
app.use(express.json({ limit: '2mb' }));
app.use((_req, res, next) => { res.setHeader('X-Content-Type-Options', 'nosniff'); next(); });

db.get(); // muat / buat database

app.get('/api/health', (_req, res) => res.json({ ok: true, time: new Date().toISOString() }));
app.use('/api/auth', require('./routes/auth'));
app.use('/api', require('./routes/content'));
app.use('/api', require('./routes/infaq'));
app.use('/api', require('./routes/shop'));

const dataDir = path.dirname(process.env.DB_FILE || path.join(__dirname, '..', 'data', 'db.json'));
app.use('/uploads', express.static(path.join(dataDir, 'uploads'), { maxAge: '7d' }));

app.use('/api', (_req, _res, next) => next(new ApiError(404, 'Endpoint tidak ditemukan', 'NOT_FOUND')));

// Sajikan build web Flutter bila ada (satu server untuk API + web)
const webDir = path.join(__dirname, '..', '..', 'mobile', 'build', 'web');
if (fs.existsSync(webDir)) {
  app.use(express.static(webDir));
  app.use((req, res, next) => (req.method === 'GET' ? res.sendFile(path.join(webDir, 'index.html')) : next()));
}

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
  app.listen(PORT, () => console.log(`API Masjid Saifillah berjalan di http://localhost:${PORT}`));
}
module.exports = app;
