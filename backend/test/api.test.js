const test = require('node:test');
const assert = require('node:assert');
const os = require('os');
const path = require('path');
const fs = require('fs');

const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'masjid-'));
process.env.DB_FILE = path.join(dir, 'db.json');
process.env.NODE_ENV = 'development';
const app = require('../src/server');

let base, server;
test.before(async () => { await new Promise((r) => { server = app.listen(0, r); }); base = `http://127.0.0.1:${server.address().port}/api`; });

async function call(method, url, body, token) {
  const res = await fetch(base + url, { method, headers: { 'content-type': 'application/json', ...(token ? { authorization: 'Bearer ' + token } : {}) }, body: body ? JSON.stringify(body) : undefined });
  return { status: res.status, body: await res.json().catch(() => ({})) };
}
const login = async (id, pw) => (await call('POST', '/auth/login', { identifier: id, password: pw })).body.token;

test('register + OTP + login', async () => {
  const r = await call('POST', '/auth/register', { name: 'Budi', phone: '0813 1111 2222', password: 'rahasia123', agree: true, merchant: true });
  assert.equal(r.status, 201);
  assert.ok(r.body.devCode);
  const bad = await call('POST', '/auth/otp/verify', { identifier: '081311112222', purpose: 'register', code: '000000' });
  assert.equal(bad.status, 400);
  const ok = await call('POST', '/auth/otp/verify', { identifier: '081311112222', purpose: 'register', code: r.body.devCode });
  assert.equal(ok.status, 200);
  assert.equal(ok.body.user.isMerchant, true);
  const l = await call('POST', '/auth/login', { identifier: '081311112222', password: 'rahasia123' });
  assert.equal(l.status, 200);
  assert.equal((await call('POST', '/auth/login', { identifier: '081311112222', password: 'salah' })).status, 401);
});

test('public content + auth guard', async () => {
  assert.equal((await call('GET', '/kajian')).body.items.length > 0, true);
  assert.equal((await call('GET', '/infaq/categories')).body.items.length, 6);
  assert.equal((await call('GET', '/cctv')).status, 401);
  assert.equal((await call('GET', '/reports/cash')).body.balance > 0, true);
});

test('infaq: create, pay, receipt, campaign total', async () => {
  const t = await login('081234567890', 'demo1234');
  const camp = (await call('GET', '/infaq/featured')).body.campaign;
  assert.ok(camp);
  const bad = await call('POST', '/donations', { categoryId: 'umum', amount: 10, method: 'qris' }, t);
  assert.equal(bad.status, 400);
  const c = await call('POST', '/donations', { categoryId: 'pembangunan', campaignId: camp.id, amount: 100000, method: 'qris' }, t);
  assert.equal(c.status, 201);
  const p = await call('POST', `/payments/${c.body.payment.ref}/simulate`, null, t);
  assert.equal(p.body.payment.status, 'paid');
  const h = await call('GET', '/donations', null, t);
  assert.equal(h.body.items[0].receiptNo.startsWith('INF-'), true);
  assert.equal(h.body.yearTotal, 100000);
  const camp2 = (await call('GET', '/infaq/featured')).body.campaign;
  assert.equal(camp2.collected, camp.collected + 100000);
});

test('shop: order -> merchant flow -> stock', async () => {
  const buyer = await login('081234567890', 'demo1234');
  const seller = await login('081211112222', 'demo1234');
  const products = (await call('GET', '/shop/products?category=Makanan')).body.items;
  const kurma = products.find((p) => p.name.startsWith('Kurma'));
  const o = await call('POST', '/shop/orders', { items: [{ productId: kurma.id, qty: 2 }], pickup: 'masjid', method: 'qris', roundUp: true }, buyer);
  assert.equal(o.status, 201);
  assert.equal(o.body.payment.amount, 170000);
  assert.equal((await call('GET', '/shop/orders', null, buyer)).body.items.length, 0); // belum bayar
  await call('POST', `/payments/${o.body.payment.ref}/simulate`, null, buyer);
  const orderId = o.body.orders[0].id;
  assert.equal((await call('GET', '/merchant/me', null, seller)).body.newOrders, 1);
  assert.equal((await call('PATCH', `/merchant/orders/${orderId}`, { action: 'ready' }, seller)).status, 400);
  for (const a of ['accept', 'ready']) assert.equal((await call('PATCH', `/merchant/orders/${orderId}`, { action: a }, seller)).status, 200);
  assert.equal((await call('POST', `/shop/orders/${orderId}/complete`, null, buyer)).body.status, 'done');
  assert.equal((await call('GET', `/shop/products/${kurma.id}`)).body.stock, kurma.stock - 2);
  // pembelian toko sendiri ditolak
  assert.equal((await call('POST', '/shop/orders', { items: [{ productId: kurma.id, qty: 1 }], method: 'qris' }, seller)).status, 400);
});

test('merchant product CRUD + admin guard', async () => {
  const seller = await login('081211112222', 'demo1234');
  const p = await call('POST', '/merchant/products', { name: 'Gamis', price: 250000, stock: 5, category: 'Busana Muslim', pickup: { masjid: true, antar: false } }, seller);
  assert.equal(p.status, 201);
  assert.equal((await call('POST', '/merchant/products', { name: '', price: 1, stock: 1, category: 'Buku' }, seller)).status, 400);
  assert.equal((await call('POST', '/kajian', { title: 'x', startsAt: new Date().toISOString(), category: 'Fiqih' }, seller)).status, 403);
  const admin = await login('081200000000', 'admin12345');
  assert.equal((await call('POST', '/kegiatan', { title: 'Tabligh', type: 'dkm', at: new Date().toISOString() }, admin)).status, 201);
});

test('cleanup', () => { server.closeAllConnections(); server.close(); });
