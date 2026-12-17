// Penyimpanan hybrid: JSON lokal + sinkronisasi otomatis ke MongoDB (jika MONGODB_URI disetel).
// Semua endpoint tetap memakai db.get() dan db.save() tanpa perlu diubah satu per satu.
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
let syncChain = Promise.resolve();

function writeLocalFile(snapshot) {
  fs.mkdirSync(path.dirname(FILE), { recursive: true });
  const tmp = FILE + '.tmp';
  fs.writeFileSync(tmp, JSON.stringify(snapshot, null, 2));
  fs.renameSync(tmp, FILE);
}

function loadLocalOrSeed() {
  if (fs.existsSync(FILE)) {
    return JSON.parse(fs.readFileSync(FILE, 'utf8'));
  }
  const built = require('./seed').build();
  writeLocalFile(built);
  return built;
}

async function writeAllToMongo(snapshot) {
  const mdb = await mongo.getDb();
  for (const key of LIST_KEYS) {
    const col = mdb.collection(key);
    const docs = Array.isArray(snapshot[key]) ? snapshot[key] : [];
    await col.deleteMany({});
    if (docs.length > 0) {
      await col.insertMany(docs.map((d) => ({ ...d })));
    }
  }
  await mdb.collection('app_meta').replaceOne(
    { _id: 'singleton' },
    {
      _id: 'singleton',
      counters: snapshot.counters || {},
      settings: snapshot.settings || {},
      _campaignId: snapshot._campaignId || null,
    },
    { upsert: true },
  );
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
  for (const key of LIST_KEYS) {
    const docs = await mdb.collection(key).find({}, { projection: { _id: 0 } }).toArray();
    loaded[key] = docs;
  }
  return loaded;
}

function queueMongoSync(snapshot) {
  if (!mongo.isConfigured()) return Promise.resolve();
  const clone = JSON.parse(JSON.stringify(snapshot));
  syncChain = syncChain
    .then(() => writeAllToMongo(clone))
    .catch((err) => console.error('Gagal sinkron ke MongoDB:', err.message));
  return syncChain;
}

async function init() {
  if (!mongo.isConfigured()) {
    return get();
  }
  const fromMongo = await readAllFromMongo();
  if (fromMongo) {
    data = fromMongo;
    writeLocalFile(data);
    return data;
  }
  // MongoDB masih kosong: isi dari db.json atau seed awal
  data = loadLocalOrSeed();
  await writeAllToMongo(data);
  return data;
}

function save() {
  if (!data) return;
  writeLocalFile(data);
  queueMongoSync(data);
}

function get() {
  if (data) return data;
  data = loadLocalOrSeed();
  return data;
}

async function reset() {
  data = require('./seed').build();
  writeLocalFile(data);
  if (mongo.isConfigured()) {
    await writeAllToMongo(data);
  }
  return data;
}

function nextSeq(key) {
  const d = get();
  d.counters[key] = (d.counters[key] || 0) + 1;
  return d.counters[key];
}

module.exports = { init, get, save, reset, nextSeq };
