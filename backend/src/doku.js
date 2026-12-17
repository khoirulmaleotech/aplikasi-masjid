const crypto = require('crypto');
const { ApiError } = require('./util');

const TARGET = '/checkout/v1/payment';
const NOTIFICATION_TARGET = '/api/payments/doku/notifications';

function credentials() {
  const clientId = process.env.DOKU_CLIENT_ID;
  const secretKey = process.env.DOKU_SECRET_KEY;
  if (!clientId || !secretKey) throw new ApiError(503, 'Kredensial DOKU belum dikonfigurasi', 'PAYMENT_CONFIG');
  return { clientId, secretKey };
}

function digest(body) {
  return crypto.createHash('sha256').update(body).digest('base64');
}

function signature({ clientId, requestId, timestamp, target, body, secretKey, response = false }) {
  const parts = [
    `Client-Id:${clientId}`,
    `Request-Id:${requestId}`,
    `${response ? 'Response' : 'Request'}-Timestamp:${timestamp}`,
    `Request-Target:${target}`,
    `Digest:${digest(body)}`,
  ];
  return 'HMACSHA256=' + crypto.createHmac('sha256', secretKey).update(parts.join('\n')).digest('base64');
}

function sameSignature(received, expected) {
  if (typeof received !== 'string') return false;
  const a = Buffer.from(received);
  const b = Buffer.from(expected);
  return a.length === b.length && crypto.timingSafeEqual(a, b);
}

async function createCheckout({ ref, amount }) {
  const { clientId, secretKey } = credentials();
  const requestId = crypto.randomUUID();
  const timestamp = new Date().toISOString();
  const payload = {
    order: { amount, invoice_number: ref, currency: 'IDR' },
    payment: { payment_due_date: 60, payment_method_types: ['QRIS'] },
  };
  const body = JSON.stringify(payload);
  const endpoint = process.env.DOKU_ENV === 'production' ? 'https://api.doku.com' : 'https://api-sandbox.doku.com';
  let response;
  try {
    response = await fetch(endpoint + TARGET, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'client-id': clientId,
        'request-id': requestId,
        'request-timestamp': timestamp,
        signature: signature({ clientId, requestId, timestamp, target: TARGET, body, secretKey }),
      },
      body,
      signal: AbortSignal.timeout(15000),
    });
  } catch (_) {
    throw new ApiError(502, 'DOKU tidak dapat dihubungi. Coba lagi.', 'PAYMENT_GATEWAY');
  }
  const raw = await response.text();
  const responseTimestamp = response.headers.get('response-timestamp');
  const responseSignature = response.headers.get('signature');
  if (!responseTimestamp || !sameSignature(responseSignature, signature({ clientId, requestId, timestamp: responseTimestamp, target: TARGET, body: raw, secretKey, response: true }))) {
    throw new ApiError(502, 'Tanda tangan respons DOKU tidak valid', 'PAYMENT_GATEWAY');
  }
  let result;
  try { result = JSON.parse(raw); } catch (_) { throw new ApiError(502, 'Respons DOKU tidak valid', 'PAYMENT_GATEWAY'); }
  const checkout = result.response;
  const url = checkout && checkout.payment && checkout.payment.url;
  const invoice = checkout && checkout.order && checkout.order.invoice_number;
  const returnedAmount = checkout && checkout.order && checkout.order.amount;
  if (!response.ok || invoice !== ref || Number(returnedAmount) !== amount || typeof url !== 'string' || !/^https:\/\//.test(url)) {
    throw new ApiError(502, 'DOKU gagal membuat pembayaran. Coba lagi.', 'PAYMENT_GATEWAY');
  }
  return { url, requestId };
}

function verifyNotification(headers, rawBody) {
  const { clientId, secretKey } = credentials();
  const requestId = headers['request-id'];
  const timestamp = headers['request-timestamp'];
  if (headers['client-id'] !== clientId || typeof requestId !== 'string' || typeof timestamp !== 'string') {
    throw new ApiError(401, 'Notifikasi DOKU tidak valid', 'INVALID_SIGNATURE');
  }
  const expected = signature({ clientId, requestId, timestamp, target: NOTIFICATION_TARGET, body: rawBody, secretKey });
  if (!sameSignature(headers.signature, expected)) throw new ApiError(401, 'Tanda tangan DOKU tidak valid', 'INVALID_SIGNATURE');
  try { return JSON.parse(rawBody.toString('utf8')); } catch (_) { throw new ApiError(400, 'Notifikasi DOKU bukan JSON', 'VALIDATION'); }
}

module.exports = { createCheckout, verifyNotification, signature, NOTIFICATION_TARGET };
