// Penyimpanan JSON sederhana (cukup untuk satu masjid / MVP).
// Untuk skala besar, ganti isi file ini dengan PostgreSQL/SQLite tanpa mengubah route.
const fs = require('fs');
const path = require('path');

const FILE = process.env.DB_FILE || path.join(__dirname, '..', 'data', 'db.json');
let data = null;

function save() {
  fs.mkdirSync(path.dirname(FILE), { recursive: true });
  const tmp = FILE + '.tmp';
  fs.writeFileSync(tmp, JSON.stringify(data, null, 2));
  fs.renameSync(tmp, FILE);
}
function get() {
  if (data) return data;
  if (fs.existsSync(FILE)) {
    data = JSON.parse(fs.readFileSync(FILE, 'utf8'));
  } else {
    data = require('./seed').build();
    save();
  }
  return data;
}
function reset() {
  data = require('./seed').build();
  save();
  return data;
}
function nextSeq(key) {
  const d = get();
  d.counters[key] = (d.counters[key] || 0) + 1;
  return d.counters[key];
}
module.exports = { get, save, reset, nextSeq };
