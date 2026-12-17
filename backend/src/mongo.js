const { MongoClient } = require('mongodb');

let client = null;
let connectPromise = null;

function isConfigured() {
  return Boolean(process.env.MONGODB_URI);
}

async function connect() {
  if (!isConfigured()) throw new Error('MONGODB_URI belum disetel');
  if (client) return client;
  if (!connectPromise) {
    const c = new MongoClient(process.env.MONGODB_URI, {
      maxPoolSize: 10,
      serverSelectionTimeoutMS: 5000,
    });
    connectPromise = c.connect().then(() => {
      client = c;
      return client;
    }).catch((err) => {
      connectPromise = null;
      throw err;
    });
  }
  return connectPromise;
}

async function getDb() {
  const c = await connect();
  return c.db(process.env.MONGODB_DB || 'masjid_saifillah');
}

async function collection(name) {
  const db = await getDb();
  return db.collection(name);
}

async function ping() {
  if (!isConfigured()) return false;
  const db = await getDb();
  await db.command({ ping: 1 });
  return true;
}

async function close() {
  if (client) {
    await client.close();
    client = null;
    connectPromise = null;
  }
}

module.exports = { isConfigured, connect, getDb, collection, ping, close };
