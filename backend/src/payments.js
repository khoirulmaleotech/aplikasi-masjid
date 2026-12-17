const db = require('./db');
const { uid, now, ApiError } = require('./util');
const doku = require('./doku');

const PROVIDER = process.env.PAYMENT_PROVIDER || 'mock';
if (!['mock', 'doku'].includes(PROVIDER)) throw new Error('PAYMENT_PROVIDER tidak dikenal');
const handlers = {}; // kind -> fn(payment)

function onPaid(kind, fn) { handlers[kind] = fn; }

function instructionsFor(method, amount, ref) {
  if (method === 'qris') return { type: 'qris', qrString: `MOCK-QRIS|${ref}|${amount}`, note: 'Scan dengan GoPay, OVO, DANA, atau m-banking' };
  if (method === 'va') return { type: 'va', bank: 'BCA', number: '8077' + ref.replace(/\D/g, '').slice(-10).padStart(10, '0'), note: 'Bayar lewat ATM / m-banking' };
  return { type: 'transfer', bank: 'Bank Syariah (rekening DKM)', number: '0000000000', holder: 'DKM Masjid Saifillah', note: 'Transfer lalu tunggu konfirmasi manual DKM' };
}

async function createPayment({ kind, amount, method, targetIds, userId }) {
  if (!['qris', 'va', 'tf'].includes(method)) throw new ApiError(400, 'Metode pembayaran tidak dikenal', 'VALIDATION');
  if (PROVIDER === 'doku' && method === 'va') throw new ApiError(400, 'Virtual Account belum aktif untuk DOKU', 'PAYMENT_METHOD');
  const ref = 'PAY' + uid().replace(/[^a-zA-Z0-9]/g, '').slice(0, 20).toUpperCase();
  const checkout = PROVIDER === 'doku' && method !== 'tf' ? await doku.createCheckout({ ref, amount }) : null;
  const p = {
    id: uid(), ref, kind, amount, method, targetIds, userId,
    status: 'pending', createdAt: now(), paidAt: null,
    expiresAt: new Date(Date.now() + (checkout ? 60 : 24 * 60) * 60 * 1000).toISOString(),
    instructions: checkout ? { type: 'checkout', url: checkout.url, note: 'Selesaikan pembayaran di halaman DOKU.' } : instructionsFor(method, amount, ref),
    ...(checkout ? { dokuRequestId: checkout.requestId } : {}),
  };
  return p;
}

function markPaid(ref) {
  const d = db.get();
  const p = d.payments.find((x) => x.ref === ref);
  if (!p) throw new ApiError(404, 'Pembayaran tidak ditemukan', 'NOT_FOUND');
  if (p.status === 'paid') return p;
  if (p.status !== 'pending') throw new ApiError(409, 'Pembayaran tidak lagi menunggu', 'PAYMENT_STATUS');
  p.status = 'paid';
  p.paidAt = now();
  if (handlers[p.kind]) handlers[p.kind](p);
  db.save();
  return p;
}
module.exports = { PROVIDER, createPayment, markPaid, onPaid };
