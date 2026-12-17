const express = require('express');
const fs = require('fs');
const path = require('path');
const db = require('../db');
const { auth } = require('../auth');
const payments = require('../payments');
const { notify } = require('../notify');
const { ApiError, wrap, uid, now, toInt, requireFields } = require('../util');

const r = express.Router();
const UPLOAD_DIR = path.join(path.dirname(process.env.DB_FILE || path.join(__dirname, '..', '..', 'data', 'db.json')), 'uploads');
const DELIVERY_FEE = 5000;
const ROUNDUP_STEP = 5000;
const CATEGORIES = ['Makanan', 'Busana Muslim', 'Buku', 'Perlengkapan Ibadah', 'Jasa'];

const merchantOf = (userId) => db.get().merchants.find((m) => m.userId === userId);
function requireMerchant(req, _res, next) {
  const m = merchantOf(req.user.id);
  if (!m) return next(new ApiError(403, 'Anda belum membuka toko', 'NO_MERCHANT'));
  req.merchant = m;
  next();
}
const pubProduct = (p) => {
  const m = db.get().merchants.find((x) => x.id === p.merchantId);
  return { id: p.id, name: p.name, price: p.price, category: p.category, stock: p.stock, description: p.description, imageUrl: p.imageUrl, pickup: p.pickup, active: p.active, merchant: m ? { id: m.id, name: m.name, block: m.block, open: m.open } : null };
};
const pubOrder = (o) => {
  const d = db.get();
  const m = d.merchants.find((x) => x.id === o.merchantId);
  const buyer = d.users.find((u) => u.id === o.buyerId);
  return { id: o.id, no: o.no, status: o.status, items: o.items, subtotal: o.subtotal, deliveryFee: o.deliveryFee, total: o.subtotal + o.deliveryFee, pickup: o.pickup, paymentRef: o.paymentRef, createdAt: o.createdAt, updatedAt: o.updatedAt, merchant: m ? { id: m.id, name: m.name } : null, buyerName: buyer ? buyer.name : '' };
};

// Pesanan yang tidak dibayar dalam 30 menit dibatalkan dan stoknya dikembalikan
function sweepExpired() {
  const d = db.get();
  const limit = Date.now() - 30 * 60_000;
  let changed = false;
  for (const o of d.orders) {
    if (o.status === 'pending_payment' && new Date(o.createdAt).getTime() < limit) {
      o.status = 'cancelled'; o.updatedAt = now(); restock(o); changed = true;
      const p = d.payments.find((x) => x.ref === o.paymentRef);
      if (p && p.status === 'pending') p.status = 'expired';
    }
  }
  if (changed) db.save();
}
r.use((_req, _res, next) => { sweepExpired(); next(); });

// ---- Katalog publik
r.get('/shop/categories', (_req, res) => res.json({ items: CATEGORIES }));
r.get('/shop/products', (req, res) => {
  const d = db.get();
  let list = d.products.filter((p) => p.active && d.merchants.some((m) => m.id === p.merchantId && m.open));
  if (req.query.category && req.query.category !== 'Semua') list = list.filter((p) => p.category === req.query.category);
  if (req.query.merchantId) list = list.filter((p) => p.merchantId === req.query.merchantId);
  const q = String(req.query.q || '').trim().toLowerCase();
  if (q) list = list.filter((p) => p.name.toLowerCase().includes(q) || (d.merchants.find((m) => m.id === p.merchantId) || {}).name?.toLowerCase().includes(q));
  res.json({ items: list.map(pubProduct) });
});
r.get('/shop/products/:id', (req, res) => {
  const p = db.get().products.find((x) => x.id === req.params.id && x.active);
  if (!p) throw new ApiError(404, 'Produk tidak ditemukan', 'NOT_FOUND');
  res.json(pubProduct(p));
});
r.get('/shop/merchants/:id', (req, res) => {
  const m = db.get().merchants.find((x) => x.id === req.params.id);
  if (!m) throw new ApiError(404, 'Toko tidak ditemukan', 'NOT_FOUND');
  res.json({ id: m.id, name: m.name, block: m.block, open: m.open });
});

// ---- Checkout
payments.onPaid('order', (p) => {
  const d = db.get();
  for (const id of p.targetIds) {
    const o = d.orders.find((x) => x.id === id);
    if (!o || o.status !== 'pending_payment') continue;
    o.status = 'paid';
    o.updatedAt = p.paidAt;
    const m = d.merchants.find((x) => x.id === o.merchantId);
    if (m && m.userId) notify(m.userId, 'Pesanan baru', `${o.items.map((i) => `${i.name} × ${i.qty}`).join(', ')}`, 'toko', '/merchant');
  }
  notify(p.userId, 'Pembayaran berhasil', 'Penjual sedang menyiapkan pesanan Anda', 'toko', '/pesanan');
  if (p.meta && p.meta.roundUp > 0) {
    const seq = db.nextSeq('donation');
    d.donations.push({ id: uid(), userId: p.userId, categoryId: 'umum', campaignId: null, title: 'Pembulatan belanja Toko Jamaah', amount: p.meta.roundUp, method: p.method, anonymous: false, status: 'paid', createdAt: p.createdAt, paidAt: p.paidAt, receiptNo: `INF-${new Date().getFullYear()}-${String(seq).padStart(6, '0')}`, paymentRef: p.ref });
  }
});

r.post('/shop/orders', auth, wrap(async (req, res) => {
  const b = req.body || {};
  const d = db.get();
  if (!Array.isArray(b.items) || !b.items.length) throw new ApiError(400, 'Keranjang kosong', 'VALIDATION');
  const pickup = b.pickup === 'antar' ? 'antar' : 'masjid';
  const byMerchant = new Map();
  const want = new Map();
  for (const it of b.items) {
    const qty = toInt(it.qty, 0, 1, 99);
    if (!qty) throw new ApiError(400, 'Jumlah tidak valid', 'VALIDATION');
    want.set(it.productId, (want.get(it.productId) || 0) + qty);
  }
  for (const [pid, qty] of want) {
    const p = d.products.find((x) => x.id === pid && x.active);
    if (!p) throw new ApiError(400, 'Ada produk yang sudah tidak tersedia', 'UNAVAILABLE');
    const m = d.merchants.find((x) => x.id === p.merchantId);
    if (!m || !m.open) throw new ApiError(400, `${m ? m.name : 'Toko'} sedang tutup`, 'UNAVAILABLE');
    if (m.userId === req.user.id) throw new ApiError(400, 'Tidak bisa membeli produk toko sendiri', 'VALIDATION');
    if (p.stock < qty) throw new ApiError(400, `Stok ${p.name} tidak cukup`, 'OUT_OF_STOCK');
    if (!p.pickup[pickup]) throw new ApiError(400, `${p.name} tidak tersedia untuk metode pengambilan ini`, 'VALIDATION');
    if (!byMerchant.has(m.id)) byMerchant.set(m.id, []);
    byMerchant.get(m.id).push({ p, qty });
  }
  const orders = [];
  let total = 0;
  for (const [merchantId, lines] of byMerchant) {
    const subtotal = lines.reduce((s, l) => s + l.p.price * l.qty, 0);
    const deliveryFee = pickup === 'antar' ? DELIVERY_FEE : 0;
    total += subtotal + deliveryFee;
    orders.push({
      id: uid(), no: 'TJ-' + String(db.nextSeq('order')), buyerId: req.user.id, merchantId, pickup, subtotal, deliveryFee, status: 'pending_payment',
      items: lines.map((l) => ({ productId: l.p.id, name: l.p.name, price: l.p.price, qty: l.qty })), createdAt: now(), updatedAt: now(),
    });
  }
  const roundUp = b.roundUp ? (ROUNDUP_STEP - (total % ROUNDUP_STEP)) % ROUNDUP_STEP : 0;
  const pay = await payments.createPayment({ kind: 'order', amount: total + roundUp, method: b.method || 'qris', targetIds: orders.map((o) => o.id), userId: req.user.id });
  pay.meta = { roundUp };
  for (const lines of byMerchant.values()) {
    for (const { p, qty } of lines) p.stock -= qty;
  }
  d.payments.push(pay);
  orders.forEach((o) => { o.paymentRef = pay.ref; d.orders.push(o); });
  db.save();
  res.status(201).json({ orders: orders.map(pubOrder), payment: pay, roundUp });
}));

function restock(o) {
  const d = db.get();
  for (const it of o.items) { const p = d.products.find((x) => x.id === it.productId); if (p) p.stock += it.qty; }
}

r.post('/payments/:ref/cancel', auth, wrap(async (req, res) => {
  const d = db.get();
  const p = d.payments.find((x) => x.ref === req.params.ref && x.userId === req.user.id && x.kind === 'order');
  if (!p) throw new ApiError(404, 'Pembayaran tidak ditemukan', 'NOT_FOUND');
  if (p.dokuRequestId) throw new ApiError(403, 'Pembayaran DOKU tidak dapat dibatalkan dari aplikasi', 'FORBIDDEN');
  if (p.status !== 'pending') throw new ApiError(400, 'Pembayaran sudah diproses', 'VALIDATION');
  p.status = 'cancelled';
  for (const o of d.orders.filter((x) => x.paymentRef === p.ref && x.status === 'pending_payment')) { o.status = 'cancelled'; o.updatedAt = now(); restock(o); }
  db.save();
  res.json({ ok: true });
}));

r.get('/shop/orders', auth, (req, res) => {
  const list = db.get().orders.filter((o) => o.buyerId === req.user.id && (o.status !== 'pending_payment' || (payments.PROVIDER === 'doku' && db.get().payments.some((p) => p.ref === o.paymentRef && p.dokuRequestId)))).sort((a, b) => b.createdAt.localeCompare(a.createdAt));
  res.json({ items: list.map(pubOrder) });
});
r.post('/shop/orders/:id/complete', auth, wrap(async (req, res) => {
  const o = db.get().orders.find((x) => x.id === req.params.id && x.buyerId === req.user.id);
  if (!o) throw new ApiError(404, 'Pesanan tidak ditemukan', 'NOT_FOUND');
  if (o.status !== 'ready') throw new ApiError(400, 'Pesanan belum siap diambil', 'VALIDATION');
  o.status = 'done'; o.updatedAt = now();
  db.save();
  res.json(pubOrder(o));
}));

// ---- Merchant
r.post('/merchant/register', auth, wrap(async (req, res) => {
  const b = req.body || {};
  requireFields(b, ['name']);
  if (merchantOf(req.user.id)) throw new ApiError(409, 'Anda sudah memiliki toko', 'EXISTS');
  const m = { id: uid(), userId: req.user.id, name: String(b.name).trim().slice(0, 60), block: String(b.block || req.user.block || ''), open: true, createdAt: now() };
  db.get().merchants.push(m);
  db.save();
  res.status(201).json(m);
}));
r.get('/merchant/me', auth, requireMerchant, (req, res) => {
  const d = db.get();
  const m = req.merchant;
  const mine = d.orders.filter((o) => o.merchantId === m.id);
  const month = now().slice(0, 7);
  const counted = (o) => ['paid', 'preparing', 'ready', 'done'].includes(o.status);
  res.json({
    merchant: m,
    monthSales: mine.filter((o) => counted(o) && o.createdAt.slice(0, 7) === month).reduce((s, o) => s + o.subtotal, 0),
    newOrders: mine.filter((o) => o.status === 'paid').length,
    toDeliver: mine.filter((o) => o.pickup === 'antar' && ['paid', 'preparing', 'ready'].includes(o.status)).length,
    activeProducts: d.products.filter((p) => p.merchantId === m.id && p.active).length,
    balance: mine.filter((o) => o.status === 'done').reduce((s, o) => s + o.subtotal, 0),
  });
});
r.patch('/merchant/me', auth, requireMerchant, wrap(async (req, res) => {
  const b = req.body || {};
  if (b.name !== undefined && String(b.name).trim()) req.merchant.name = String(b.name).trim().slice(0, 60);
  if (typeof b.open === 'boolean') req.merchant.open = b.open;
  db.save();
  res.json(req.merchant);
}));
r.get('/merchant/orders', auth, requireMerchant, (req, res) => {
  let list = db.get().orders.filter((o) => o.merchantId === req.merchant.id && o.status !== 'pending_payment');
  if (req.query.status) list = list.filter((o) => req.query.status.split(',').includes(o.status));
  list.sort((a, b) => b.createdAt.localeCompare(a.createdAt));
  res.json({ items: list.map(pubOrder) });
});
const FLOW = { accept: ['paid', 'preparing'], reject: ['paid', 'rejected'], ready: ['preparing', 'ready'], done: ['ready', 'done'] };
r.patch('/merchant/orders/:id', auth, requireMerchant, wrap(async (req, res) => {
  const o = db.get().orders.find((x) => x.id === req.params.id && x.merchantId === req.merchant.id);
  if (!o) throw new ApiError(404, 'Pesanan tidak ditemukan', 'NOT_FOUND');
  const step = FLOW[req.body && req.body.action];
  if (!step) throw new ApiError(400, 'Aksi tidak valid', 'VALIDATION');
  if (o.status !== step[0]) throw new ApiError(400, 'Status pesanan tidak sesuai', 'VALIDATION');
  o.status = step[1]; o.updatedAt = now();
  if (o.status === 'rejected') restock(o);
  const titles = { preparing: ['Pesanan diproses', 'Penjual sedang menyiapkan pesanan Anda'], ready: ['Pesanan siap diambil', `${o.items[0].name} dari ${req.merchant.name}`], rejected: ['Pesanan ditolak', `${req.merchant.name} tidak dapat memproses pesanan. Hubungi pengurus untuk refund.`] };
  if (titles[o.status]) notify(o.buyerId, titles[o.status][0], titles[o.status][1], 'toko', '/pesanan');
  db.save();
  res.json(pubOrder(o));
}));

function saveImage(dataUrl) {
  const m = /^data:image\/(png|jpeg|webp);base64,([A-Za-z0-9+/=]+)$/.exec(dataUrl || '');
  if (!m) throw new ApiError(400, 'Format foto harus PNG, JPEG, atau WebP', 'VALIDATION');
  const buf = Buffer.from(m[2], 'base64');
  if (buf.length > 700 * 1024) throw new ApiError(400, 'Ukuran foto maksimal 700 KB', 'VALIDATION');
  fs.mkdirSync(UPLOAD_DIR, { recursive: true });
  const name = uid() + '.' + (m[1] === 'jpeg' ? 'jpg' : m[1]);
  fs.writeFileSync(path.join(UPLOAD_DIR, name), buf);
  return '/uploads/' + name;
}
function readProductBody(b, existing) {
  const out = {};
  if (!existing || b.name !== undefined) { if (!String(b.name || '').trim()) throw new ApiError(400, 'Nama produk wajib diisi', 'VALIDATION'); out.name = String(b.name).trim().slice(0, 80); }
  if (!existing || b.price !== undefined) { const v = toInt(b.price, 0); if (v < 500) throw new ApiError(400, 'Harga tidak valid', 'VALIDATION'); out.price = v; }
  if (!existing || b.stock !== undefined) out.stock = toInt(b.stock, 0, 0, 100000);
  if (!existing || b.category !== undefined) { if (!CATEGORIES.includes(b.category) && b.category !== 'Perlengkapan') throw new ApiError(400, 'Kategori tidak valid', 'VALIDATION'); out.category = b.category === 'Perlengkapan' ? 'Perlengkapan Ibadah' : b.category; }
  if (b.description !== undefined) out.description = String(b.description).slice(0, 1000);
  if (b.pickup) out.pickup = { masjid: !!b.pickup.masjid, antar: !!b.pickup.antar };
  if (out.pickup && !out.pickup.masjid && !out.pickup.antar) throw new ApiError(400, 'Pilih minimal satu cara pengambilan', 'VALIDATION');
  if (b.active !== undefined) out.active = !!b.active;
  if (b.image) out.imageUrl = saveImage(b.image);
  return out;
}
r.get('/merchant/products', auth, requireMerchant, (req, res) => {
  res.json({ items: db.get().products.filter((p) => p.merchantId === req.merchant.id).map(pubProduct) });
});
r.post('/merchant/products', auth, requireMerchant, wrap(async (req, res) => {
  const data = readProductBody(req.body || {}, false);
  const p = { id: uid(), merchantId: req.merchant.id, description: '', imageUrl: null, active: true, pickup: { masjid: true, antar: false }, createdAt: now(), ...data };
  db.get().products.push(p);
  db.save();
  res.status(201).json(pubProduct(p));
}));
r.patch('/merchant/products/:id', auth, requireMerchant, wrap(async (req, res) => {
  const p = db.get().products.find((x) => x.id === req.params.id && x.merchantId === req.merchant.id);
  if (!p) throw new ApiError(404, 'Produk tidak ditemukan', 'NOT_FOUND');
  Object.assign(p, readProductBody(req.body || {}, true));
  db.save();
  res.json(pubProduct(p));
}));
r.delete('/merchant/products/:id', auth, requireMerchant, wrap(async (req, res) => {
  const p = db.get().products.find((x) => x.id === req.params.id && x.merchantId === req.merchant.id);
  if (!p) throw new ApiError(404, 'Produk tidak ditemukan', 'NOT_FOUND');
  p.active = false;
  db.save();
  res.json({ ok: true });
}));

module.exports = r;
