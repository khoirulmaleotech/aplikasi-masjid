// Reset database ke data awal: npm run seed
require('./env');
const db = require('./db');
const mongo = require('./mongo');

(async () => {
  await db.reset();
  await mongo.close();
  console.log('Database direset ke data awal.');
})().catch((err) => {
  console.error('Gagal mereset database:', err);
  process.exit(1);
});
