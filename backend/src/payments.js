// Lapisan pembayaran.
// Mendukung provider "digitalcity" (DOKU QRIS via https://digitalcity.id)
// dan "mock" (simulasi dev via POST /api/payments/:ref/simulate).
const db = require('./db');
const { uid, now, ApiError } = require('./util');

const PROVIDER = process.env.PAYMENT_PROVIDER || 'mock';
const BASE_URL = (process.env.DIGITALCITY_BASE_URL || 'https://digitalcity.id').replace(/\/+$/, '');
const CALLBACK_URL = process.env.DIGITALCITY_CALLBACK_URL || 'http://157.245.199.198/api/payment/maleo/qrcallback';

const handlers = {}; // kind -> fn(payment)
const listeners = new Map(); // ref -> Set<fn(payment)>
let cachedToken = null;

function onPaid(kind, fn) { handlers[kind] = fn; }
function subscribe(ref, fn) {
  if (!listeners.has(ref)) listeners.set(ref, new Set());
  listeners.get(ref).add(fn);
  return () => {
    const set = listeners.get(ref);
    if (!set) return;
    set.delete(fn);
    if (set.size === 0) listeners.delete(ref);
  };
}

function instructionsFor(method, amount, ref) {
  if (method === 'qris') return { type: 'qris', qrString: `MOCK-QRIS|${ref}|${amount}`, note: 'Scan dengan GoPay, OVO, DANA, atau m-banking' };
  if (method === 'va') return { type: 'va', bank: 'BCA', number: '8077' + ref.replace(/\D/g, '').slice(-10).padStart(10, '0'), note: 'Bayar lewat ATM / m-banking' };
  return { type: 'transfer', bank: 'Bank Syariah (rekening DKM)', number: '0000000000', holder: 'DKM Masjid Saifillah', note: 'Transfer lalu tunggu konfirmasi manual DKM' };
}

async function digitalCityLogin() {
  const email = process.env.DIGITALCITY_EMAIL;
  const password = process.env.DIGITALCITY_PASSWORD;
  if (!email || !password) throw new ApiError(500, 'Kredensial payment gateway belum disetel', 'SERVER');

  const res = await fetch(`${BASE_URL}/api/partners/login/`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password }),
  });
  const body = await res.json().catch(() => ({}));
  if (!res.ok || !body.token) {
    throw new ApiError(502, body.message || 'Gagal login ke payment gateway', 'GATEWAY');
  }
  cachedToken = body.token;
  return cachedToken;
}

async function createDigitalCityQris({ ref, amount, description }) {
  let token = cachedToken || await digitalCityLogin();
  const payload = {
    order_id: ref,
    basic_price: amount,
    is_charge_fee_merchant: false,
    description: description || 'Infaq',
    callback_url: CALLBACK_URL,
  };

  let res = await fetch(`${BASE_URL}/api/partners/order_create_by_doku_qris/`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Token ${token}`,
    },
    body: JSON.stringify(payload),
  });

  if (res.status === 401 || res.status === 403) {
    token = await digitalCityLogin();
    res = await fetch(`${BASE_URL}/api/partners/order_create_by_doku_qris/`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Token ${token}`,
      },
      body: JSON.stringify(payload),
    });
  }

  const body = await res.json().catch(() => ({}));
  if (!res.ok || !body.data || !body.data.payment_code) {
    throw new ApiError(502, body.message || 'Gagal membuat QRIS di payment gateway', 'GATEWAY');
  }
  return body.data;
}

async function createPayment({ kind, amount, method, targetIds, userId, description }) {
  if (!['qris', 'va', 'tf'].includes(method)) throw new ApiError(400, 'Metode pembayaran tidak dikenal', 'VALIDATION');
  const d = db.get();
  const prefix = kind === 'order' ? 'SAIFIL-ORD-' : 'SAIFIL-';
  const ref = prefix + uid().slice(0, 8).toUpperCase();

  let totalAmount = amount;
  let expiresAt = new Date(Date.now() + 24 * 3600 * 1000).toISOString();
  let instructions = instructionsFor(method, amount, ref);
  let gateway = null;

  if (PROVIDER === 'digitalcity' && method === 'qris') {
    const gw = await createDigitalCityQris({
      ref,
      amount,
      description: description || (kind === 'order' ? 'Belanja Toko Jamaah' : 'Infaq'),
    });
    gateway = gw;
    if (gw.amount) totalAmount = Math.round(Number(gw.amount));
    if (typeof gw.expired_payment === 'string' && gw.expired_payment.includes('|')) {
      const [dPart, tPart] = gw.expired_payment.split('|').map((s) => s.trim());
      const parsed = new Date(`${dPart}T${tPart}+07:00`);
      if (!Number.isNaN(parsed.getTime())) expiresAt = parsed.toISOString();
    }
    instructions = {
      type: 'qris',
      qrString: gw.payment_code,
      note: 'Scan QRIS dengan GoPay, OVO, DANA, atau m-banking',
    };
  }

  const p = {
    id: uid(), ref, kind, basicPrice: amount, amount: totalAmount, method, targetIds, userId,
    status: 'pending', createdAt: now(), paidAt: null, expiresAt, instructions,
    ...(gateway ? { gateway } : {}),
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
  const set = listeners.get(ref);
  if (set) {
    for (const fn of [...set]) fn(p);
  }
  return p;
}

module.exports = { PROVIDER, createPayment, markPaid, onPaid, subscribe };
