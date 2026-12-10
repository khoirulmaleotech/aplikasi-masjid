const jwt = require('jsonwebtoken');
const db = require('./db');
const { ApiError } = require('./util');

const isProd = process.env.NODE_ENV === 'production';
if (isProd && !process.env.JWT_SECRET) {
  throw new Error('JWT_SECRET wajib diisi di production');
}
const SECRET = process.env.JWT_SECRET || 'dev-only-secret-jangan-dipakai-di-production';

const sign = (user) => jwt.sign({ sub: user.id, role: user.role }, SECRET, { expiresIn: '30d' });

function publicUser(u) {
  const d = db.get();
  const merchant = d.merchants.find((m) => m.userId === u.id);
  return {
    id: u.id,
    name: u.name,
    phone: u.phone,
    email: u.email || null,
    block: u.block || '',
    role: u.role,
    verified: !!u.verified,
    isMerchant: !!merchant,
    merchantId: merchant ? merchant.id : null,
    settings: u.settings,
  };
}

function authOptional(req, _res, next) {
  const h = req.headers.authorization || '';
  if (h.startsWith('Bearer ')) {
    try {
      const p = jwt.verify(h.slice(7), SECRET);
      const user = db.get().users.find((u) => u.id === p.sub);
      if (user) req.user = user;
    } catch (_) { /* token tidak valid: dianggap tamu */ }
  }
  next();
}
function auth(req, res, next) {
  authOptional(req, res, () => {
    if (!req.user) return next(new ApiError(401, 'Silakan masuk terlebih dahulu', 'UNAUTHORIZED'));
    next();
  });
}
function admin(req, res, next) {
  auth(req, res, () => {
    if (req.user.role !== 'admin') return next(new ApiError(403, 'Khusus pengurus DKM', 'FORBIDDEN'));
    next();
  });
}
module.exports = { sign, publicUser, auth, authOptional, admin, isProd };
