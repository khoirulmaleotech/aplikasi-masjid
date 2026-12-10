const db = require('./db');
const { uid, now } = require('./util');
function notify(userId, title, body, type, route) {
  db.get().notifications.push({ id: uid(), userId, readBy: [], title, body, type, route, at: now() });
}
module.exports = { notify };
