const express = require('express');
const db = require('../db');
const { auth, admin, authOptional } = require('../auth');
const { ApiError, wrap, uid, now, requireFields, toInt } = require('../util');

const r = express.Router();

// ---- Konfigurasi publik
r.get('/config', (_req, res) => {
  const s = db.get().settings;
  res.json({ mosque: s.mosque, paymentMock: require('../payments').PROVIDER === 'mock' });
});

// ---- Kajian
const startOfDay = (iso) => { const d = new Date(iso); d.setHours(0, 0, 0, 0); return d.getTime(); };
r.get('/kajian', authOptional, (req, res) => {
  const d = db.get();
  let list = [...d.kajian].sort((a, b) => a.startsAt.localeCompare(b.startsAt));
  if (req.query.category && req.query.category !== 'Semua') list = list.filter((k) => k.category === req.query.category);
  if (req.query.date) {
    const t = startOfDay(req.query.date);
    list = list.filter((k) => startOfDay(k.startsAt) === t);
  } else {
    const t0 = startOfDay(now());
    list = list.filter((k) => startOfDay(k.startsAt) >= t0);
  }
  const mine = new Set(req.user ? d.reminders.filter((x) => x.userId === req.user.id).map((x) => x.kajianId) : []);
  res.json({ items: list.map((k) => ({ ...k, reminded: mine.has(k.id) })) });
});
r.get('/kajian/:id', authOptional, (req, res) => {
  const d = db.get();
  const k = d.kajian.find((x) => x.id === req.params.id);
  if (!k) throw new ApiError(404, 'Kajian tidak ditemukan', 'NOT_FOUND');
  const reminded = !!req.user && d.reminders.some((x) => x.userId === req.user.id && x.kajianId === k.id);
  res.json({ ...k, reminded });
});
r.post('/kajian/:id/remind', auth, wrap(async (req, res) => {
  const d = db.get();
  const k = d.kajian.find((x) => x.id === req.params.id);
  if (!k) throw new ApiError(404, 'Kajian tidak ditemukan', 'NOT_FOUND');
  const i = d.reminders.findIndex((x) => x.userId === req.user.id && x.kajianId === k.id);
  if (i >= 0) d.reminders.splice(i, 1); else d.reminders.push({ userId: req.user.id, kajianId: k.id });
  db.save();
  res.json({ reminded: i < 0 });
}));
r.post('/kajian', admin, wrap(async (req, res) => {
  const b = req.body || {};
  requireFields(b, ['title', 'startsAt', 'category']);
  const k = { id: uid(), title: b.title, speaker: b.speaker || '', place: b.place || '', category: b.category, slot: b.slot || '', startsAt: new Date(b.startsAt).toISOString(), live: !!b.live, summary: b.summary || '', posterUrl: null };
  db.get().kajian.push(k);
  db.save();
  res.status(201).json(k);
}));

// ---- Kegiatan & pengumuman
r.get('/kegiatan', (req, res) => {
  let list = [...db.get().kegiatan];
  const t = req.query.type;
  if (t && t !== 'semua') list = list.filter((k) => k.type === t);
  list.sort((a, b) => a.at.localeCompare(b.at));
  res.json({ items: list });
});
r.post('/kegiatan', admin, wrap(async (req, res) => {
  const b = req.body || {};
  requireFields(b, ['title', 'type', 'at']);
  if (!['pengumuman', 'dkm', 'rt'].includes(b.type)) throw new ApiError(400, 'Tipe tidak valid', 'VALIDATION');
  const k = { id: uid(), type: b.type, title: b.title, body: b.body || '', place: b.place || '', at: new Date(b.at).toISOString(), pinned: !!b.pinned };
  const d = db.get();
  d.kegiatan.push(k);
  if (k.type === 'pengumuman') d.notifications.push({ id: uid(), userId: null, readBy: [], title: 'Pengumuman DKM', body: k.title, type: 'kegiatan', route: '/kegiatan', at: now() });
  db.save();
  res.status(201).json(k);
}));

// ---- Notifikasi
r.get('/notifications', auth, (req, res) => {
  const items = db.get().notifications
    .filter((n) => n.userId === null || n.userId === req.user.id)
    .sort((a, b) => b.at.localeCompare(a.at))
    .map((n) => ({ id: n.id, title: n.title, body: n.body, type: n.type, route: n.route, at: n.at, read: n.readBy.includes(req.user.id) }));
  res.json({ items, unread: items.filter((n) => !n.read).length });
});
r.post('/notifications/read', auth, (req, res) => {
  for (const n of db.get().notifications) {
    if (n.userId === null || n.userId === req.user.id) { if (!n.readBy.includes(req.user.id)) n.readBy.push(req.user.id); }
  }
  db.save();
  res.json({ ok: true });
});

// ---- Laporan kas
r.get('/reports/cash', (req, res) => {
  const d = db.get();
  const month = /^\d{4}-\d{2}$/.test(req.query.month || '') ? req.query.month : now().slice(0, 7);
  const infaqIn = (d.donations || [])
    .filter((x) => x.status === 'paid')
    .map((x) => ({
      id: x.id,
      type: 'in',
      title: x.title || 'Infaq',
      note: x.receiptNo || x.paymentRef || 'QRIS',
      amount: Number(x.amount || 0),
      at: x.paidAt || x.createdAt,
    }));
  const manualEntries = (d.cashEntries || []).filter((e) => !e.donationId);
  const all = [...infaqIn, ...manualEntries];
  const balance = d.settings.cashOpeningBalance + all.reduce((s, e) => s + (e.type === 'in' ? e.amount : -e.amount), 0);
  const inMonth = all.filter((e) => e.at.slice(0, 7) === month).sort((a, b) => b.at.localeCompare(a.at));
  const sum = (t) => inMonth.filter((e) => e.type === t).reduce((s, e) => s + e.amount, 0);
  res.json({ month, balance, totalIn: sum('in'), totalOut: sum('out'), entries: inMonth, asOf: now(), managedBy: 'DKM Masjid Saifillah, Cluster Sevilla BSD' });
});
r.post('/reports/cash', admin, wrap(async (req, res) => {
  const b = req.body || {};
  requireFields(b, ['type', 'title', 'amount']);
  if (!['in', 'out'].includes(b.type)) throw new ApiError(400, 'Tipe tidak valid', 'VALIDATION');
  const amount = toInt(b.amount, 0, 1);
  if (!amount) throw new ApiError(400, 'Nominal tidak valid', 'VALIDATION');
  const e = { id: uid(), type: b.type, title: b.title, note: b.note || '', amount, at: b.at ? new Date(b.at).toISOString() : now() };
  db.get().cashEntries.push(e);
  db.save();
  res.status(201).json(e);
}));

// ---- CCTV (hanya jamaah yang sudah masuk akun)
r.get('/cctv', auth, (_req, res) => res.json({ items: db.get().cameras }));

// ---- Bantuan
r.get('/help/faq', (_req, res) => res.json({ items: db.get().faq, whatsapp: db.get().settings.mosque.whatsapp }));

module.exports = r;
