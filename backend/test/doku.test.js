const test = require('node:test');
const assert = require('node:assert/strict');
const os = require('node:os');
const path = require('node:path');
const fs = require('node:fs');
const crypto = require('node:crypto');

process.env.DB_FILE = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'masjid-doku-')), 'db.json');
process.env.NODE_ENV = 'development';
process.env.PAYMENT_PROVIDER = 'doku';
process.env.DOKU_ENV = 'sandbox';
process.env.DOKU_CLIENT_ID = 'test-client';
process.env.DOKU_SECRET_KEY = 'test-secret';

const doku = require('../src/doku');
const app = require('../src/server');
const db = require('../src/db');
const originalFetch = global.fetch;
let failGateway = false;
let checkoutCalls = [];

global.fetch = async (url, options) => {
  if (!String(url).startsWith('https://api-sandbox.doku.com/')) return originalFetch(url, options);
  if (failGateway) throw new Error('network down');
  assert.equal(url, 'https://api-sandbox.doku.com/checkout/v1/payment');
  const request = JSON.parse(options.body);
  checkoutCalls.push(request);
  assert.equal(options.headers.signature, doku.signature({ clientId: 'test-client', requestId: options.headers['request-id'], timestamp: options.headers['request-timestamp'], target: '/checkout/v1/payment', body: options.body, secretKey: 'test-secret' }));
  const responseBody = JSON.stringify({ response: { order: { invoice_number: request.order.invoice_number, amount: request.order.amount }, payment: { url: 'https://sandbox.doku.com/checkout-link-v2/test' } } });
  const responseTimestamp = new Date().toISOString();
  return new Response(responseBody, { status: 200, headers: { 'response-timestamp': responseTimestamp, signature: doku.signature({ clientId: 'test-client', requestId: options.headers['request-id'], timestamp: responseTimestamp, target: '/checkout/v1/payment', body: responseBody, secretKey: 'test-secret', response: true }) } });
};

let server, base;
test.before(async () => {
  await new Promise((resolve) => { server = app.listen(0, '127.0.0.1', resolve); });
  base = `http://127.0.0.1:${server.address().port}/api`;
});
test.after(() => { server.closeAllConnections(); server.close(); global.fetch = originalFetch; });

async function call(method, route, body, token, headers = {}) {
  const response = await originalFetch(base + route, { method, headers: { 'content-type': 'application/json', ...(token ? { authorization: 'Bearer ' + token } : {}), ...headers }, body: body === undefined ? undefined : typeof body === 'string' ? body : JSON.stringify(body) });
  return { status: response.status, body: await response.json() };
}

async function login(phone, password) {
  const response = await call('POST', '/auth/login', { identifier: phone, password });
  return response.body.token;
}

function notification(ref, amount, status = 'SUCCESS') {
  const body = JSON.stringify({ order: { invoice_number: ref, amount }, transaction: { status, date: new Date().toISOString() } });
  const requestId = crypto.randomUUID();
  const timestamp = new Date().toISOString();
  return { body, headers: { 'client-id': 'test-client', 'request-id': requestId, 'request-timestamp': timestamp, signature: doku.signature({ clientId: 'test-client', requestId, timestamp, target: doku.NOTIFICATION_TARGET, body, secretKey: 'test-secret' }) } };
}

test('DOKU checkout, authenticated notification, and duplicate delivery', async () => {
  const user = await login('081234567890', 'demo1234');
  const admin = await login('081200000000', 'admin12345');
  const created = await call('POST', '/donations', { categoryId: 'umum', amount: 42000, method: 'qris' }, user);
  assert.equal(created.status, 201);
  assert.equal(created.body.payment.instructions.type, 'checkout');
  assert.equal(checkoutCalls.at(-1).payment.payment_method_types[0], 'QRIS');
  const ref = created.body.payment.ref;
  assert.equal((await call('POST', `/payments/${ref}/simulate`, {}, user)).status, 404);
  assert.equal((await call('POST', `/payments/${ref}/confirm`, {}, admin)).status, 403);
  const adminResponse = await originalFetch(base.replace(/\/api$/, '/admin/api') + `/collections/payments/${created.body.payment.id}`, { method: 'PUT', headers: { 'content-type': 'application/json', authorization: 'Bearer ' + admin }, body: JSON.stringify({ status: 'paid' }) });
  assert.equal(adminResponse.status, 403);
  const signed = notification(ref, 42000);
  assert.equal((await call('POST', '/payments/doku/notifications', signed.body, null, signed.headers)).status, 200);
  assert.equal((await call('POST', '/payments/doku/notifications', signed.body, null, signed.headers)).status, 200);
  assert.equal(db.get().donations.filter((x) => x.paymentRef === ref && x.status === 'paid').length, 1);
  assert.equal((await call('GET', '/payments/' + ref, undefined, user)).body.payment.status, 'paid');
});

test('QRIS only, and wrong signature or amount cannot mark a payment paid', async () => {
  const user = await login('081234567890', 'demo1234');
  assert.deepEqual((await call('GET', '/config')).body.paymentMethods, ['qris', 'tf']);
  assert.equal((await call('POST', '/donations', { categoryId: 'umum', amount: 51000, method: 'va' }, user)).status, 400);
  const created = await call('POST', '/donations', { categoryId: 'umum', amount: 51000, method: 'qris' }, user);
  assert.equal(created.status, 201);
  assert.deepEqual(checkoutCalls.at(-1).payment.payment_method_types, ['QRIS']);
  const ref = created.body.payment.ref;
  const signed = notification(ref, 51000);
  assert.equal((await call('POST', '/payments/doku/notifications', signed.body.replace('51000', '51001'), null, signed.headers)).status, 401);
  const wrongAmount = notification(ref, 51001);
  assert.equal((await call('POST', '/payments/doku/notifications', wrongAmount.body, null, wrongAmount.headers)).status, 400);
  const failed = notification(ref, 51000, 'FAILED');
  assert.equal((await call('POST', '/payments/doku/notifications', failed.body, null, failed.headers)).status, 200);
  assert.equal(db.get().payments.find((p) => p.ref === ref).status, 'pending');
});

test('gateway failure does not create an order or decrement stock', async () => {
  const user = await login('081234567890', 'demo1234');
  const product = db.get().products[0];
  const stock = product.stock;
  const count = db.get().orders.length;
  failGateway = true;
  const result = await call('POST', '/shop/orders', { items: [{ productId: product.id, qty: 1 }], method: 'qris' }, user);
  failGateway = false;
  assert.equal(result.status, 502);
  assert.equal(product.stock, stock);
  assert.equal(db.get().orders.length, count);
});

test('paid DOKU shop order becomes visible to the merchant once', async () => {
  const buyer = await login('081234567890', 'demo1234');
  const seller = await login('081211112222', 'demo1234');
  const product = db.get().products[0];
  const created = await call('POST', '/shop/orders', { items: [{ productId: product.id, qty: 1 }], method: 'qris' }, buyer);
  assert.equal(created.status, 201);
  const ref = created.body.payment.ref;
  assert.ok((await call('GET', '/shop/orders', undefined, buyer)).body.items.some((o) => o.paymentRef === ref && o.status === 'pending_payment'));
  assert.equal((await call('POST', `/payments/${ref}/cancel`, {}, buyer)).status, 403);
  const signed = notification(ref, created.body.payment.amount);
  assert.equal((await call('POST', '/payments/doku/notifications', signed.body, null, signed.headers)).status, 200);
  assert.equal((await call('POST', '/payments/doku/notifications', signed.body, null, signed.headers)).status, 200);
  assert.equal((await call('GET', '/merchant/me', undefined, seller)).body.newOrders, 1);
});
