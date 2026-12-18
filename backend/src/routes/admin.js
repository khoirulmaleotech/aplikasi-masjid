const express = require('express');
const bcrypt = require('bcryptjs');
const db = require('../db');
const { admin } = require('../auth');
const storage = require('../storage');
const { ApiError, wrap, uid, now } = require('../util');

const r = express.Router();

const COLLECTIONS = [
  'users',
  'categories',
  'campaigns',
  'kajian',
  'kegiatan',
  'cashEntries',
  'donations',
  'payments',
  'recurring',
  'merchants',
  'products',
  'orders',
  'cameras',
  'faq',
  'notifications',
  'reminders',
  'otps',
  'settings',
  'counters',
];

function sanitizeItem(name, item) {
  if (name === 'users' && item && typeof item === 'object') {
    const { passwordHash, ...rest } = item;
    return rest;
  }
  return item;
}

function getCollectionOrThrow(d, name) {
  if (!COLLECTIONS.includes(name) || !(name in d)) {
    throw new ApiError(404, `Koleksi "${name}" tidak ditemukan`, 'NOT_FOUND');
  }
  return d[name];
}

r.use(admin);

r.get('/dashboard', wrap(async (_req, res) => {
  const d = db.get();
  const month = now().slice(0, 7);

  const opening = Number((d.settings && d.settings.cashOpeningBalance) || 0);
  const paidDonations = (d.donations || []).filter((x) => x.status === 'paid');
  const infaqCashIn = paidDonations.map((x) => ({
    id: x.id,
    type: 'in',
    source: 'infaq',
    title: x.title || 'Infaq',
    note: x.receiptNo || x.paymentRef || 'QRIS',
    amount: Number(x.amount || 0),
    at: x.paidAt || x.createdAt,
  }));
  const manualCash = (d.cashEntries || []).filter((e) => !e.donationId).map((e) => ({ ...e, source: 'manual' }));
  const cashAll = [...infaqCashIn, ...manualCash];
  const cashBalance = opening + cashAll.reduce((s, e) => s + (e.type === 'in' ? Number(e.amount || 0) : -Number(e.amount || 0)), 0);
  const cashMonthIn = cashAll.filter((e) => e.type === 'in' && String(e.at || '').slice(0, 7) === month).reduce((s, e) => s + Number(e.amount || 0), 0);
  const cashMonthOut = cashAll.filter((e) => e.type === 'out' && String(e.at || '').slice(0, 7) === month).reduce((s, e) => s + Number(e.amount || 0), 0);

  const totalDonations = paidDonations.reduce((s, x) => s + Number(x.amount || 0), 0);

  const orders = d.orders || [];
  const paidOrders = orders.filter((o) => ['paid', 'preparing', 'ready', 'done'].includes(o.status));
  const totalShopSales = paidOrders.reduce((s, o) => s + Number(o.subtotal || 0), 0);

  const upcomingKajian = (d.kajian || []).filter((k) => k.startsAt && k.startsAt >= now().slice(0, 10)).length;

  const recentDonations = [...paidDonations]
    .sort((a, b) => String(b.paidAt || b.createdAt || '').localeCompare(String(a.paidAt || a.createdAt || '')))
    .slice(0, 5)
    .map((x) => ({
      id: x.id,
      ref: x.receiptNo || x.paymentRef || '-',
      title: x.title,
      amount: x.amount,
      at: x.paidAt || x.createdAt,
    }));

  const recentOrders = [...orders]
    .sort((a, b) => String(b.createdAt || '').localeCompare(String(a.createdAt || '')))
    .slice(0, 5)
    .map((o) => ({
      id: o.id,
      no: o.no,
      status: o.status,
      total: Number(o.subtotal || 0) + Number(o.deliveryFee || 0),
      at: o.createdAt,
    }));

  const recentCash = [...cashAll]
    .sort((a, b) => String(b.at || '').localeCompare(String(a.at || '')))
    .slice(0, 5);

  res.json({
    stats: {
      cashBalance,
      cashMonthIn,
      cashMonthOut,
      donationsCount: paidDonations.length,
      donationsTotal: totalDonations,
      usersCount: (d.users || []).length,
      merchantsCount: (d.merchants || []).length,
      productsCount: (d.products || []).filter((p) => p.active).length,
      ordersPaidCount: paidOrders.length,
      shopSalesTotal: totalShopSales,
      upcomingKajian,
      kegiatanCount: (d.kegiatan || []).length,
    },
    campaigns: (d.campaigns || []).filter((c) => c.active),
    recentDonations,
    recentOrders,
    recentCash,
  });
}));

r.post('/upload', wrap(async (req, res) => {
  const { dataUrl, folder } = req.body || {};
  const m = /^data:image\/(png|jpeg|webp);base64,([A-Za-z0-9+/=]+)$/.exec(dataUrl || '');
  if (!m) throw new ApiError(400, 'Format gambar harus PNG, JPEG, atau WebP', 'VALIDATION');
  const buf = Buffer.from(m[2], 'base64');
  if (buf.length > 3 * 1024 * 1024) throw new ApiError(400, 'Ukuran gambar maksimal 3 MB', 'VALIDATION');
  const ext = m[1] === 'jpeg' ? 'jpg' : m[1];
  const safeFolder = folder === 'products' ? 'products' : 'posters';
  const url = await storage.saveUploadedImage(buf, ext, `image/${m[1]}`, safeFolder);
  res.json({ url });
}));

r.get('/collections', wrap(async (_req, res) => {
  const d = db.get();
  const list = COLLECTIONS.filter((name) => name in d).map((name) => {
    const val = d[name];
    const isList = Array.isArray(val);
    return {
      name,
      type: isList ? 'list' : 'object',
      count: isList ? val.length : Object.keys(val || {}).length,
    };
  });
  res.json({ collections: list });
}));

r.get('/collections/:name', wrap(async (req, res) => {
  const d = db.get();
  const { name } = req.params;
  const val = getCollectionOrThrow(d, name);
  if (Array.isArray(val)) {
    const items = val.map((item, idx) => ({
      ...(item.id ? {} : { _idx: idx }),
      ...sanitizeItem(name, item),
    }));
    return res.json({ name, type: 'list', items });
  }
  res.json({ name, type: 'object', item: val });
}));

r.post('/collections/:name', wrap(async (req, res) => {
  const d = db.get();
  const { name } = req.params;
  const val = getCollectionOrThrow(d, name);
  if (!Array.isArray(val)) {
    throw new ApiError(400, `Koleksi "${name}" bukan bertipe list`, 'VALIDATION');
  }

  const payload = { ...(req.body || {}) };
  delete payload._idx;

  if (name === 'users') {
    const rawPass = payload.password ? String(payload.password) : 'masjid12345';
    delete payload.password;
    payload.passwordHash = bcrypt.hashSync(rawPass, 10);
    if (!payload.role) payload.role = 'jamaah';
    if (payload.verified === undefined) payload.verified = true;
    if (!payload.settings) {
      payload.settings = { adzan: true, kajian: true, pesanan: true, dark: false };
    }
  }

  if (name !== 'faq' && !payload.id) {
    payload.id = uid();
  }
  if (!payload.createdAt && ['users', 'merchants', 'products', 'orders', 'donations'].includes(name)) {
    payload.createdAt = now();
  }

  val.unshift(payload);
  db.save();
  res.status(201).json({ item: sanitizeItem(name, payload) });
}));

r.put('/collections/:name/:id', wrap(async (req, res) => {
  const d = db.get();
  const { name, id } = req.params;
  const val = getCollectionOrThrow(d, name);
  const payload = { ...(req.body || {}) };
  delete payload._idx;

  if (!Array.isArray(val)) {
    d[name] = { ...val, ...payload };
    db.save();
    return res.json({ item: d[name] });
  }

  let idx = val.findIndex((x) => String(x.id) === String(id));
  if (idx === -1 && id.startsWith('_idx_')) {
    const parsed = Number(id.slice(5));
    if (Number.isInteger(parsed) && parsed >= 0 && parsed < val.length) idx = parsed;
  }
  if (idx === -1) throw new ApiError(404, 'Data tidak ditemukan', 'NOT_FOUND');

  const current = val[idx];
  if (name === 'users') {
    if (payload.password) {
      payload.passwordHash = bcrypt.hashSync(String(payload.password), 10);
    } else {
      payload.passwordHash = current.passwordHash;
    }
    delete payload.password;
  }

  val[idx] = { ...current, ...payload };
  db.save();
  res.json({ item: sanitizeItem(name, val[idx]) });
}));

r.delete('/collections/:name/:id', wrap(async (req, res) => {
  const d = db.get();
  const { name, id } = req.params;
  const val = getCollectionOrThrow(d, name);
  if (!Array.isArray(val)) {
    throw new ApiError(400, `Koleksi "${name}" tidak bisa dihapus`, 'VALIDATION');
  }

  let idx = val.findIndex((x) => String(x.id) === String(id));
  if (idx === -1 && id.startsWith('_idx_')) {
    const parsed = Number(id.slice(5));
    if (Number.isInteger(parsed) && parsed >= 0 && parsed < val.length) idx = parsed;
  }
  if (idx === -1) throw new ApiError(404, 'Data tidak ditemukan', 'NOT_FOUND');

  if (name === 'users' && val[idx].id === req.user.id) {
    throw new ApiError(400, 'Tidak bisa menghapus akun admin yang sedang login', 'VALIDATION');
  }

  val.splice(idx, 1);
  db.save();
  res.json({ ok: true });
}));

module.exports = r;
