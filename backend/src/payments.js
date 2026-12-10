// Lapisan pembayaran. Provider "mock" membuat pembayaran simulasi yang bisa
// dilunasi lewat POST /api/payments/:ref/simulate (hanya saat PAYMENT_PROVIDER=mock).
// Untuk produksi, implementasikan createPayment() dengan Midtrans/Xendit dan
// panggil markPaid() dari endpoint webhook gateway (verifikasi signature wajib).
const db = require('./db');
const { uid, now, ApiError } = require('./util');

const PROVIDER = process.env.PAYMENT_PROVIDER || 'mock';
const handlers = {}; // kind -> fn(payment)

function onPaid(kind, fn) { handlers[kind] = fn; }

function instructionsFor(method, amount, ref) {
  if (method === 'qris') return { type: 'qris', qrString: `MOCK-QRIS|${ref}|${amount}`, note: 'Scan dengan GoPay, OVO, DANA, atau m-banking' };
  if (method === 'va') return { type: 'va', bank: 'BCA', number: '8077' + ref.replace(/\D/g, '').slice(-10).padStart(10, '0'), note: 'Bayar lewat ATM / m-banking' };
  return { type: 'transfer', bank: 'Bank Syariah (rekening DKM)', number: '0000000000', holder: 'DKM Masjid Saifillah', note: 'Transfer lalu tunggu konfirmasi manual DKM' };
}

function createPayment({ kind, amount, method, targetIds, userId }) {
  if (!['qris', 'va', 'tf'].includes(method)) throw new ApiError(400, 'Metode pembayaran tidak dikenal', 'VALIDATION');
  const d = db.get();
  const ref = 'PAY-' + uid().slice(0, 8).toUpperCase();
  const p = {
    id: uid(), ref, kind, amount, method, targetIds, userId,
    status: 'pending', createdAt: now(), paidAt: null,
    expiresAt: new Date(Date.now() + 24 * 3600 * 1000).toISOString(),
    instructions: instructionsFor(method, amount, ref),
  };
  d.payments.push(p);
  db.save();
  return p;
}

function markPaid(ref) {
  const d = db.get();
  const p = d.payments.find((x) => x.ref === ref);
  if (!p) throw new ApiError(404, 'Pembayaran tidak ditemukan', 'NOT_FOUND');
  if (p.status === 'paid') return p;
  p.status = 'paid';
  p.paidAt = now();
  if (handlers[p.kind]) handlers[p.kind](p);
  db.save();
  return p;
}
module.exports = { PROVIDER, createPayment, markPaid, onPaid };
