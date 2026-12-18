// Penyimpanan hybrid teroptimasi: cache memori + tulis lokal non-blocking + sinkronisasi
// MongoDB per-koleksi (hanya koleksi yang berubah) dengan debounce agar hemat CPU & I/O.
const fs = require('fs');
const path = require('path');
const mongo = require('./mongo');

const FILE = process.env.DB_FILE || path.join(__dirname, '..', 'data', 'db.json');
const LIST_KEYS = [
  'users', 'otps', 'categories', 'campaigns', 'kajian', 'reminders',
  'kegiatan', 'cashEntries', 'cameras', 'donations', 'recurring',
  'payments', 'merchants', 'products', 'orders', 'faq', 'notifications',
];

let data = null;
let syncTimer = null;
let syncChain = Promise.resolve();
const lastSynced = {}; // key -> serialized JSON string terakhir yang tersinkron ke MongoDB

function serializeMeta(snapshot) {
  return JSON.stringify({
    counters: snapshot.counters || {},
    settings: snapshot.settings || {},
    _campaignId: snapshot._campaignId || null,
  });
}

function recordBaseline(snapshot) {
  for (const key of LIST_KEYS) {
    lastSynced[key] = JSON.stringify(Array.isArray(snapshot[key]) ? snapshot[key] : []);
  }
  lastSynced.app_meta = serializeMeta(snapshot);
}

function writeLocalFileSync(snapshot) {
  fs.mkdirSync(path.dirname(FILE), { recursive: true });
  const tmp = FILE + '.tmp';
  fs.writeFileSync(tmp, JSON.stringify(snapshot, null, 2));
  fs.renameSync(tmp, FILE);
}

async function writeLocalFileAsync(jsonText) {
  await fs.promises.mkdir(path.dirname(FILE), { recursive: true });
  const tmp = FILE + '.tmp';
  await fs.promises.writeFile(tmp, jsonText);
  await fs.promises.rename(tmp, FILE);
}

function loadLocalOrSeed() {
  if (fs.existsSync(FILE)) {
    return JSON.parse(fs.readFileSync(FILE, 'utf8'));
  }
  const built = require('./seed').build();
  writeLocalFileSync(built);
  return built;
}

async function ensureIndexes(mdb) {
  await Promise.all([
    mdb.collection('users').createIndex({ id: 1 }),
    mdb.collection('users').createIndex({ phone: 1 }),
    mdb.collection('payments').createIndex({ ref: 1 }),
    mdb.collection('donations').createIndex({ id: 1 }),
    mdb.collection('donations').createIndex({ userId: 1, status: 1 }),
    mdb.collection('orders').createIndex({ id: 1 }),
    mdb.collection('orders').createIndex({ buyerId: 1 }),
    mdb.collection('orders').createIndex({ merchantId: 1 }),
    mdb.collection('products').createIndex({ id: 1 }),
    mdb.collection('products').createIndex({ merchantId: 1 }),
  ]).catch(() => {});
}

async function syncDirtyToMongo(snapshot, forceAll = false) {
  const mdb = await mongo.getDb();
  const tasks = [];

  for (const key of LIST_KEYS) {
    const docs = Array.isArray(snapshot[key]) ? snapshot[key] : [];
    const serialized = JSON.stringify(docs);
    if (!forceAll && lastSynced[key] === serialized) continue;

    tasks.push((async () => {
      const col = mdb.collection(key);
      await col.deleteMany({});
      if (docs.length > 0) {
        await col.insertMany(JSON.parse(serialized));
      }
      lastSynced[key] = serialized;
    })());
  }

  const metaJson = serializeMeta(snapshot);
  if (forceAll || lastSynced.app_meta !== metaJson) {
    tasks.push((async () => {
      const meta = JSON.parse(metaJson);
      await mdb.collection('app_meta').replaceOne(
        { _id: 'singleton' },
        { _id: 'singleton', ...meta },
        { upsert: true },
      );
      lastSynced.app_meta = metaJson;
    })());
  }

  if (tasks.length > 0) {
    await Promise.all(tasks);
  }
}

async function readAllFromMongo() {
  const mdb = await mongo.getDb();
  const meta = await mdb.collection('app_meta').findOne({ _id: 'singleton' });
  const usersCount = await mdb.collection('users').estimatedDocumentCount();
  if (!meta && usersCount === 0) return null;

  const loaded = {
    counters: (meta && meta.counters) || { donation: 1283, order: 1000 },
    settings: (meta && meta.settings) || {},
    _campaignId: (meta && meta._campaignId) || null,
  };
  await Promise.all(
    LIST_KEYS.map(async (key) => {
      loaded[key] = await mdb.collection(key).find({}, { projection: { _id: 0 } }).toArray();
    }),
  );
  return loaded;
}

function scheduleBackgroundSync() {
  if (!data) return;
  const localText = JSON.stringify(data, null, 2);
  syncChain = syncChain
    .then(() => writeLocalFileAsync(localText))
    .catch((err) => console.error('Gagal menulis db.json:', err.message));

  if (!mongo.isConfigured()) return;
  if (syncTimer) clearTimeout(syncTimer);
  syncTimer = setTimeout(() => {
    syncTimer = null;
    if (!data) return;
    syncChain = syncChain
      .then(() => syncDirtyToMongo(data, false))
      .catch((err) => console.error('Gagal sinkron ke MongoDB:', err.message));
  }, 150);
}

async function init() {
  if (!mongo.isConfigured()) {
    return get();
  }
  const mdb = await mongo.getDb();
  await ensureIndexes(mdb);

  const fromMongo = await readAllFromMongo();
  if (fromMongo) {
    data = fromMongo;
    recordBaseline(data);
    writeLocalFileSync(data);
    return data;
  }
  data = loadLocalOrSeed();
  await syncDirtyToMongo(data, true);
  return data;
}

function save() {
  if (!data) return;
  scheduleBackgroundSync();
}

function get() {
  if (data) return data;
  data = loadLocalOrSeed();
  return data;
}

async function reset() {
  data = require('./seed').build();
  writeLocalFileSync(data);
  if (mongo.isConfigured()) {
    await syncDirtyToMongo(data, true);
  }
  return data;
}

function nextSeq(key) {
  const d = get();
  d.counters[key] = (d.counters[key] || 0) + 1;
  return d.counters[key];
}

module.exports = { init, get, save, reset, nextSeq };
