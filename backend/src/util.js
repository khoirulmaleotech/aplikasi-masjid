const crypto = require('crypto');

class ApiError extends Error {
  constructor(status, message, code) {
    super(message);
    this.status = status;
    this.code = code;
  }
}
const wrap = (fn) => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);
const uid = () => crypto.randomUUID();
const now = () => new Date().toISOString();

function normalizePhone(v) {
  const d = String(v || '').replace(/[^\d+]/g, '');
  if (!d) return '';
  if (d.startsWith('+')) return d.slice(1);
  if (d.startsWith('0')) return '62' + d.slice(1);
  return d;
}
function normalizeIdentifier(v) {
  const s = String(v || '').trim().toLowerCase();
  if (s.includes('@') || /[a-z]/.test(s)) return s;
  return normalizePhone(s);
}
function requireFields(body, fields) {
  for (const f of fields) {
    if (body[f] === undefined || body[f] === null || String(body[f]).trim() === '') {
      throw new ApiError(400, `Field "${f}" wajib diisi`, 'VALIDATION');
    }
  }
}
function toInt(v, def, min = 0, max = Number.MAX_SAFE_INTEGER) {
  const n = Math.floor(Number(v));
  if (!Number.isFinite(n)) return def;
  return Math.min(max, Math.max(min, n));
}
// Rate limiter sederhana di memori (per IP + kunci)
function rateLimit({ windowMs, max }) {
  const hits = new Map();
  return (req, res, next) => {
    const key = req.ip + req.baseUrl + req.path;
    const t = Date.now();
    const arr = (hits.get(key) || []).filter((x) => t - x < windowMs);
    if (arr.length >= max) {
      return next(new ApiError(429, 'Terlalu banyak percobaan, coba lagi nanti', 'RATE_LIMIT'));
    }
    arr.push(t);
    hits.set(key, arr);
    next();
  };
}
module.exports = { ApiError, wrap, uid, now, normalizePhone, normalizeIdentifier, requireFields, toInt, rateLimit };
