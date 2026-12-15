const fs = require('fs');
const path = require('path');

const DATA_DIR = path.join(__dirname, '..', 'data');
const DB_FILE = path.join(DATA_DIR, 'database.json');
const SEED_FILE = path.join(DATA_DIR, 'seed.json');

/**
 * طبقة تخزين JSON فورية للتشغيل والتجربة بدون أي تعقيد،
 * مع بنية مطابقة تماماً لجداول MySQL و PostgreSQL/Supabase المرفقة في مجلد database/
 */
function ensureDb() {
  if (!fs.existsSync(DATA_DIR)) {
    fs.mkdirSync(DATA_DIR, { recursive: true });
  }
  if (!fs.existsSync(DB_FILE)) {
    const seed = fs.readFileSync(SEED_FILE, 'utf8');
    fs.writeFileSync(DB_FILE, seed, 'utf8');
  }
}

function readDb() {
  ensureDb();
  const raw = fs.readFileSync(DB_FILE, 'utf8');
  return JSON.parse(raw);
}

function writeDb(data) {
  ensureDb();
  fs.writeFileSync(DB_FILE, JSON.stringify(data, null, 2), 'utf8');
}

function nextId(items) {
  if (!items || items.length === 0) return 1;
  return Math.max(...items.map((i) => Number(i.id) || 0)) + 1;
}

module.exports = {
  readDb,
  writeDb,
  nextId
};
