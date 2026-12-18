const express = require('express');
const db = require('../db');
const { auth, admin, authOptional } = require('../auth');
const payments = require('../payments');
const { notify } = require('../notify');
const { ApiError, wrap, uid, now, toInt, requireFields } = require('../util');

const r = express.Router();
const MIN = 1000, MAX = 1_000_000_000;

function receiptNo(seq) { return `INF-${new Date().getFullYear()}-${String(seq).padStart(6, '0')}`; }

// Dipanggil saat pembayaran donasi lunas
payments.onPaid('donation', (p) => {
  const d = db.get();
  for (const id of p.targetIds) {
    const don = d.donations.find((x) => x.id === id);
    if (!don || don.status === 'paid') continue;
    don.status = 'paid';
    don.paidAt = p.paidAt;
    don.receiptNo = p.ref;
    if (don.campaignId) {
      const c = d.campaigns.find((x) => x.id === don.campaignId);
      if (c) c.collected += don.amount;
    }
    if (don.userId) notify(don.userId, 'Infaq diterima', `Rp ${don.amount.toLocaleString('id-ID')} untuk ${don.title}`, 'infaq', `/infaq/sukses/${don.id}`);
  }
});

const cleanCategory = (c) => ({ id: c.id, name: c.name, desc: c.desc, icon: c.icon });
r.get('/infaq/categories', (_req, res) => res.json({ items: db.get().categories.filter((c) => !c.hidden).map(cleanCategory) }));

r.get('/infaq/featured', (_req, res) => {
  const active = db.get().campaigns.filter((x) => x.active === true);
  const c = active.find((x) => x.featured) || active[0] || null;
  if (!c) return res.json({ campaign: null });
  const daysLeft = Math.max(0, Math.ceil((new Date(c.deadline) - Date.now()) / 86400000));
  res.json({ campaign: { ...c, daysLeft } });
});
r.get('/infaq/campaigns', (_req, res) => res.json({ items: db.get().campaigns.filter((c) => c.active) }));

r.get('/zakat/config', (_req, res) => {
  const s = db.get().settings;
  res.json({ fitrahPerPerson: s.fitrahPerPerson, fitrahRiceKg: s.fitrahRiceKg, fidyahPerDay: s.fidyahPerDay, goldPricePerGram: s.goldPricePerGram, nisabGoldGrams: s.nisabGoldGrams });
});

const publicDonation = (x) => ({
  id: x.id, title: x.title, categoryId: x.categoryId, amount: x.amount, method: x.method, status: x.status,
  anonymous: x.anonymous, createdAt: x.createdAt, paidAt: x.paidAt, receiptNo: x.receiptNo || null, ref: x.paymentRef,
});

// Buat donasi + pembayaran
r.post('/donations', auth, wrap(async (req, res) => {
  const b = req.body || {};
  requireFields(b, ['categoryId', 'amount', 'method']);
  const d = db.get();
  const cat = d.categories.find((c) => c.id === b.categoryId);
  if (!cat) throw new ApiError(400, 'Keperluan tidak ditemukan', 'VALIDATION');
  const amount = toInt(b.amount, 0);
  if (amount < MIN || amount > MAX) throw new ApiError(400, `Nominal infaq antara Rp ${MIN.toLocaleString('id-ID')} dan Rp ${MAX.toLocaleString('id-ID')}`, 'VALIDATION');
  let campaign = null;
  if (b.campaignId) {
    campaign = d.campaigns.find((c) => c.id === b.campaignId && c.active);
    if (!campaign) throw new ApiError(400, 'Program tidak ditemukan', 'VALIDATION');
  }
  const don = {
    id: uid(), userId: req.user.id, categoryId: cat.id, campaignId: campaign ? campaign.id : null,
    title: b.title ? String(b.title).slice(0, 120) : (campaign ? campaign.title : cat.name),
    amount, method: b.method, anonymous: !!b.anonymous, status: 'pending', createdAt: now(), paidAt: null, receiptNo: null,
  };
  const pay = await payments.createPayment({ kind: 'donation', amount, method: b.method, targetIds: [don.id], userId: req.user.id, description: don.title });
  don.paymentRef = pay.ref;
  d.donations.push(don);
  db.save();
  res.status(201).json({ donation: publicDonation(don), payment: pay });
}));

r.get('/donations', auth, (req, res) => {
  let list = db.get().donations.filter((x) => x.userId === req.user.id && x.status === 'paid');
  if (req.query.category && req.query.category !== 'all') list = list.filter((x) => x.categoryId === req.query.category);
  list.sort((a, b) => b.paidAt.localeCompare(a.paidAt));
  const year = new Date().getFullYear();
  const all = db.get().donations.filter((x) => x.userId === req.user.id && x.status === 'paid' && new Date(x.paidAt).getFullYear() === year);
  res.json({ items: list.map(publicDonation), yearTotal: all.reduce((s, x) => s + x.amount, 0), yearCount: all.length, year });
});
r.get('/donations/:id', auth, (req, res) => {
  const x = db.get().donations.find((y) => y.id === req.params.id && y.userId === req.user.id);
  if (!x) throw new ApiError(404, 'Donasi tidak ditemukan', 'NOT_FOUND');
  res.json({ donation: publicDonation(x), donor: req.user.name });
});

// Pembayaran (status + SSE real-time + simulasi)
r.get('/payments/:ref', auth, (req, res) => {
  const p = db.get().payments.find((x) => x.ref === req.params.ref && x.userId === req.user.id);
  if (!p) throw new ApiError(404, 'Pembayaran tidak ditemukan', 'NOT_FOUND');
  res.json({ payment: p });
});
r.get('/payments/:ref/events', auth, (req, res) => {
  const p = db.get().payments.find((x) => x.ref === req.params.ref && x.userId === req.user.id);
  if (!p) throw new ApiError(404, 'Pembayaran tidak ditemukan', 'NOT_FOUND');
  res.setHeader('Content-Type', 'text/event-stream');
  res.setHeader('Cache-Control', 'no-cache');
  res.setHeader('Connection', 'keep-alive');
  res.setHeader('X-Accel-Buffering', 'no');
  res.flushHeaders();

  if (p.status === 'paid') {
    res.write('data: {"status":"paid"}\n\n');
    return res.end();
  }

  const unsub = payments.subscribe(p.ref, () => {
    res.write('data: {"status":"paid"}\n\n');
    unsub();
    clearInterval(keepAlive);
    res.end();
  });
  const keepAlive = setInterval(() => res.write(': ping\n\n'), 25000);
  req.on('close', () => {
    unsub();
    clearInterval(keepAlive);
  });
});
r.post('/payments/:ref/simulate', auth, wrap(async (req, res) => {
  if (payments.PROVIDER !== 'mock') throw new ApiError(404, 'Tidak tersedia', 'NOT_FOUND');
  const p = db.get().payments.find((x) => x.ref === req.params.ref && x.userId === req.user.id);
  if (!p) throw new ApiError(404, 'Pembayaran tidak ditemukan', 'NOT_FOUND');
  res.json({ payment: payments.markPaid(p.ref) });
}));
// Konfirmasi transfer manual oleh DKM
r.post('/payments/:ref/confirm', admin, wrap(async (req, res) => {
  res.json({ payment: payments.markPaid(req.params.ref) });
}));
// Callback webhook dari DigitalCity / DOKU QRIS
r.post('/payment/maleo/qrcallback', wrap(async (req, res) => {
  const b = req.body || {};
  const data = b.data && typeof b.data === 'object' ? b.data : b;
  const orderId =
    (b.order && b.order.invoice_number) ||
    data.order_id ||
    data.partner_order_id ||
    b.order_id;
  const status = String(
    (b.transaction && b.transaction.status) ||
    data.status ||
    b.status ||
    '',
  ).toLowerCase();
  const isPaid = ['lunas', 'paid', 'success', 'settled'].includes(status) || Boolean(data.settle_date);
  if (orderId && isPaid) {
    const p = db.get().payments.find(
      (x) => x.ref === orderId || (x.gateway && (x.gateway.order_id === orderId || x.gateway.partner_order_id === orderId)),
    );
    if (p) {
      p.callbackPayload = b;
      payments.markPaid(p.ref);
    }
  }
  res.json({ ok: true });
}));

// Infaq rutin
r.get('/infaq/recurring', auth, (req, res) => res.json({ items: db.get().recurring.filter((x) => x.userId === req.user.id && x.active) }));
r.post('/infaq/recurring', auth, wrap(async (req, res) => {
  const b = req.body || {};
  const amount = toInt(b.amount, 0);
  if (amount < MIN || amount > MAX) throw new ApiError(400, 'Nominal tidak valid', 'VALIDATION');
  if (!['jumat', 'bulanan'].includes(b.schedule)) throw new ApiError(400, 'Jadwal tidak valid', 'VALIDATION');
  const d = db.get();
  // satu aturan aktif per jadwal; yang lama diganti
  d.recurring.forEach((x) => { if (x.userId === req.user.id && x.schedule === b.schedule) x.active = false; });
  const item = { id: uid(), userId: req.user.id, categoryId: 'jumat', title: "Infaq Jum'at Berkah", amount, schedule: b.schedule, method: 'qris', active: true, createdAt: now() };
  d.recurring.push(item);
  db.save();
  res.status(201).json(item);
}));
r.delete('/infaq/recurring/:id', auth, wrap(async (req, res) => {
  const x = db.get().recurring.find((y) => y.id === req.params.id && y.userId === req.user.id);
  if (!x) throw new ApiError(404, 'Tidak ditemukan', 'NOT_FOUND');
  x.active = false;
  db.save();
  res.json({ ok: true });
}));

module.exports = r;
