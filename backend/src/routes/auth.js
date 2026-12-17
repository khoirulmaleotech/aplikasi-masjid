const express = require('express');
const bcrypt = require('bcryptjs');
const db = require('../db');
const { sign, publicUser, auth, isProd } = require('../auth');
const { ApiError, wrap, uid, now, normalizePhone, normalizeIdentifier, requireFields, rateLimit } = require('../util');

const r = express.Router();
const limiter = rateLimit({ windowMs: 60_000, max: 20 });
const skipOtp = () => process.env.SKIP_OTP === 'true';

function issueOtp(identifier, purpose) {
  const d = db.get();
  d.otps = d.otps.filter((o) => !(o.identifier === identifier && o.purpose === purpose));
  const code = String(Math.floor(100000 + Math.random() * 900000));
  d.otps.push({ identifier, purpose, codeHash: bcrypt.hashSync(code, 6), expiresAt: Date.now() + 5 * 60_000, tries: 0 });
  db.save();
  // TODO: kirim `code` lewat gateway WhatsApp/SMS. Di development kode dikembalikan agar mudah diuji.
  if (!isProd) console.log(`[OTP] ${identifier} (${purpose}): ${code}`);
  return isProd ? undefined : code;
}
function checkOtp(identifier, purpose, code) {
  const d = db.get();
  const o = d.otps.find((x) => x.identifier === identifier && x.purpose === purpose);
  if (!o || o.expiresAt < Date.now()) throw new ApiError(400, 'Kode kedaluwarsa, kirim ulang', 'OTP_EXPIRED');
  o.tries += 1;
  if (o.tries > 5) { d.otps = d.otps.filter((x) => x !== o); db.save(); throw new ApiError(429, 'Terlalu banyak percobaan kode', 'OTP_LOCKED'); }
  if (!bcrypt.compareSync(String(code || ''), o.codeHash)) { db.save(); throw new ApiError(400, 'Kode salah', 'OTP_INVALID'); }
  d.otps = d.otps.filter((x) => x !== o);
  db.save();
}
const findUser = (identifier) => db.get().users.find((u) =>
  u.phone === identifier ||
  (u.email && u.email === identifier) ||
  (u.username && u.username.toLowerCase() === identifier)
);

r.post('/register', limiter, wrap(async (req, res) => {
  const b = req.body || {};
  requireFields(b, ['name', 'phone', 'password']);
  if (String(b.password).length < 8) throw new ApiError(400, 'Kata sandi minimal 8 karakter', 'VALIDATION');
  if (!b.agree) throw new ApiError(400, 'Setujui syarat dan kebijakan privasi', 'VALIDATION');
  const phone = normalizePhone(b.phone);
  if (!/^62\d{8,13}$/.test(phone)) throw new ApiError(400, 'Nomor WhatsApp tidak valid', 'VALIDATION');
  const d = db.get();
  const existing = d.users.find((u) => u.phone === phone);
  if (existing && existing.verified) throw new ApiError(409, 'Nomor sudah terdaftar, silakan masuk', 'EXISTS');
  const skip = skipOtp();
  const user = existing || { id: uid(), role: 'jamaah', settings: { adzan: true, kajian: true, pesanan: true, dark: false }, createdAt: now() };
  Object.assign(user, { name: String(b.name).trim(), phone, block: String(b.block || '').trim(), verified: skip, passwordHash: bcrypt.hashSync(String(b.password), 10), wantsMerchant: !skip && !!b.merchant });
  if (!existing) d.users.push(user);
  if (skip && b.merchant && !d.merchants.some((m) => m.userId === user.id)) {
    d.merchants.push({ id: uid(), userId: user.id, name: 'Toko ' + user.name, block: user.block, open: true, createdAt: now() });
  }
  db.save();
  if (skip) return res.status(201).json({ skippedOtp: true, token: sign(user), user: publicUser(user) });
  const devCode = issueOtp(phone, 'register');
  res.status(201).json({ phone, devCode });
}));

r.post('/otp/request', limiter, wrap(async (req, res) => {
  const id = normalizeIdentifier(req.body && req.body.identifier);
  const purpose = req.body && req.body.purpose === 'register' ? 'register' : 'login';
  const user = findUser(id);
  // Respons sama baik akun ada atau tidak, agar nomor tidak bisa ditebak
  const devCode = user ? issueOtp(user.phone, purpose) : undefined;
  res.json({ sent: true, devCode });
}));

r.post('/otp/verify', limiter, wrap(async (req, res) => {
  const b = req.body || {};
  const purpose = b.purpose === 'register' ? 'register' : 'login';
  const id = normalizeIdentifier(b.identifier);
  const user = findUser(id);
  if (!user) throw new ApiError(400, 'Kode salah', 'OTP_INVALID');
  checkOtp(user.phone, purpose, b.code);
  if (!user.verified) {
    user.verified = true;
    if (user.wantsMerchant && !db.get().merchants.some((m) => m.userId === user.id)) {
      db.get().merchants.push({ id: uid(), userId: user.id, name: 'Toko ' + user.name, block: user.block, open: true, createdAt: now() });
    }
    delete user.wantsMerchant;
    db.save();
  }
  res.json({ token: sign(user), user: publicUser(user) });
}));

r.post('/login', limiter, wrap(async (req, res) => {
  const b = req.body || {};
  requireFields(b, ['identifier', 'password']);
  const user = findUser(normalizeIdentifier(b.identifier));
  if (!user || !bcrypt.compareSync(String(b.password), user.passwordHash)) throw new ApiError(401, 'Nomor atau kata sandi salah', 'BAD_CREDENTIALS');
  if (!user.verified && !skipOtp()) {
    const devCode = issueOtp(user.phone, 'register');
    return res.status(403).json({ error: 'Nomor belum diverifikasi', code: 'NOT_VERIFIED', phone: user.phone, devCode });
  }
  res.json({ token: sign(user), user: publicUser(user) });
}));

r.get('/me', auth, (req, res) => res.json({ user: publicUser(req.user) }));

r.patch('/me', auth, wrap(async (req, res) => {
  const b = req.body || {};
  const u = req.user;
  if (b.name !== undefined) { if (!String(b.name).trim()) throw new ApiError(400, 'Nama tidak boleh kosong', 'VALIDATION'); u.name = String(b.name).trim(); }
  if (b.block !== undefined) u.block = String(b.block).trim();
  if (b.settings && typeof b.settings === 'object') {
    for (const k of ['adzan', 'kajian', 'pesanan', 'dark']) if (typeof b.settings[k] === 'boolean') u.settings[k] = b.settings[k];
  }
  db.save();
  res.json({ user: publicUser(u) });
}));

r.post('/password', auth, wrap(async (req, res) => {
  const b = req.body || {};
  requireFields(b, ['current', 'next']);
  if (!bcrypt.compareSync(String(b.current), req.user.passwordHash)) throw new ApiError(400, 'Kata sandi lama salah', 'BAD_CREDENTIALS');
  if (String(b.next).length < 8) throw new ApiError(400, 'Kata sandi minimal 8 karakter', 'VALIDATION');
  req.user.passwordHash = bcrypt.hashSync(String(b.next), 10);
  req.user.passwordChangedAt = now();
  db.save();
  res.json({ ok: true });
}));

module.exports = r;
