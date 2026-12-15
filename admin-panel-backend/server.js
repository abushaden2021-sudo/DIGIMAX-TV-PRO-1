require('dotenv').config();
const express = require('express');
const cors = require('cors');
const path = require('path');
const crypto = require('crypto');

const { readDb, writeDb, nextId } = require('./services/db');
const { encryptPayload, generateActiveCode } = require('./services/cryptoService');
const { checkServerAndFailover, checkAllServers, getOrderedHostList } = require('./services/failoverService');
const { sendFcmNotification } = require('./services/fcmService');

const app = express();
const PORT = process.env.PORT || 3000;

app.use(cors());
app.use(express.json({ limit: '5mb' }));

// خدمة واجهة لوحة التحكم + النسخة التجريبية لتطبيق المشغل
app.use('/admin', express.static(path.join(__dirname, 'public', 'admin')));
app.use('/player', express.static(path.join(__dirname, 'public', 'player')));

app.get('/', (req, res) => {
  res.redirect('/admin');
});

// =========================================================
// إدارة جلسات مدير لوحة التحكم (Admin Auth)
// =========================================================
const ADMIN_USER = process.env.ADMIN_USERNAME || 'admin';
const ADMIN_PASS = process.env.ADMIN_PASSWORD || 'digimax2026';
const ACTIVE_TOKENS = new Set();

function requireAdmin(req, res, next) {
  const authHeader = req.headers.authorization || '';
  const token = authHeader.replace('Bearer ', '').trim();
  if (!token || !ACTIVE_TOKENS.has(token)) {
    return res.status(401).json({ success: false, message: 'يرجى تسجيل الدخول إلى لوحة التحكم أولاً' });
  }
  next();
}

app.post('/api/admin/login', (req, res) => {
  const { username, password } = req.body || {};
  if (username === ADMIN_USER && password === ADMIN_PASS) {
    const token = crypto.randomBytes(32).toString('hex');
    ACTIVE_TOKENS.add(token);
    return res.json({ success: true, token, admin: { username: ADMIN_USER } });
  }
  return res.status(401).json({ success: false, message: 'اسم المستخدم أو كلمة المرور غير صحيحة' });
});

// =========================================================
// بث الإشعارات الفورية للتطبيق (Server-Sent Events - Live Push)
// =========================================================
const sseClients = new Set();

app.get('/api/client/notifications/stream', (req, res) => {
  res.setHeader('Content-Type', 'text/event-stream');
  res.setHeader('Cache-Control', 'no-cache');
  res.setHeader('Connection', 'keep-alive');
  res.flushHeaders();

  const topicsParam = (req.query.topics || 'all').toString();
  const clientTopics = topicsParam.split(',').map((t) => t.trim()).filter(Boolean);
  const client = { res, topics: new Set(['all', ...clientTopics]) };
  sseClients.add(client);

  res.write(`data: ${JSON.stringify({ event: 'connected', message: 'متصل بنظام إشعارات DIGIMAX TV PRO' })}\n\n`);

  const keepAlive = setInterval(() => {
    res.write(': ping\n\n');
  }, 25000);

  req.on('close', () => {
    clearInterval(keepAlive);
    sseClients.delete(client);
  });
});

function broadcastInAppNotification(notif) {
  for (const client of sseClients) {
    if (notif.target_topic === 'all' || client.topics.has(notif.target_topic)) {
      client.res.write(`data: ${JSON.stringify({ event: 'notification', notification: notif })}\n\n`);
    }
  }
}

// =========================================================
// مسارات لوحة التحكم (Admin APIs)
// =========================================================

// 1. نظرة عامة + الإعدادات
app.get('/api/admin/dashboard', requireAdmin, (req, res) => {
  const db = readDb();
  const totalHosts = db.servers.reduce((acc, s) => {
    const bCount = (s.backup_hosts || []).filter((x) => x && x.trim()).length;
    return acc + (s.main_host ? 1 : 0) + bCount;
  }, 0);
  res.json({
    success: true,
    stats: {
      servers_count: db.servers.length,
      active_servers: db.servers.filter((s) => s.is_active).length,
      total_hosts: totalHosts,
      codes_count: db.activation_codes.length,
      active_codes: db.activation_codes.filter((c) => c.status === 'active').length,
      matches_count: db.matches.length,
      live_matches: db.matches.filter((m) => m.status === 'live').length,
      offers_count: db.offers_events.filter((o) => o.is_active).length,
      notifications_count: db.notifications.length,
      connected_clients: sseClients.size
    },
    settings: db.settings
  });
});

app.put('/api/admin/settings', requireAdmin, (req, res) => {
  const db = readDb();
  db.settings = { ...db.settings, ...req.body };
  writeDb(db);
  restartFailoverScheduler();
  res.json({ success: true, settings: db.settings });
});

// 2. إدارة السيرفرات (عدد غير محدود + 1 رئيسي + 6 احتياطية)
app.get('/api/admin/servers', requireAdmin, (req, res) => {
  const db = readDb();
  res.json({ success: true, servers: db.servers });
});

app.post('/api/admin/servers', requireAdmin, async (req, res) => {
  const db = readDb();
  const { server_name, main_host, backup_hosts = [], is_active = true, is_demo = false, priority = 1 } = req.body;
  if (!server_name || !main_host) {
    return res.status(400).json({ success: false, message: 'اسم السيرفر والهوست الرئيسي مطلوبان' });
  }
  const normalizedBackups = [0, 1, 2, 3, 4, 5].map((i) => (backup_hosts[i] || '').trim());
  const newServer = {
    id: nextId(db.servers),
    server_name: server_name.trim(),
    main_host: main_host.trim(),
    backup_hosts: normalizedBackups,
    active_host_index: 0,
    host_statuses: [],
    is_active: Boolean(is_active),
    is_demo: Boolean(is_demo),
    priority: Number(priority) || 1,
    last_checked_at: null,
    created_at: new Date().toISOString()
  };
  db.servers.push(newServer);
  writeDb(db);
  const checked = await checkServerAndFailover(newServer.id);
  res.json({ success: true, server: checked || newServer });
});

app.put('/api/admin/servers/:id', requireAdmin, async (req, res) => {
  const db = readDb();
  const idx = db.servers.findIndex((s) => s.id === Number(req.params.id));
  if (idx === -1) return res.status(404).json({ success: false, message: 'السيرفر غير موجود' });

  const srv = db.servers[idx];
  const { server_name, main_host, backup_hosts, is_active, is_demo, active_host_index, priority } = req.body;
  if (server_name !== undefined) srv.server_name = server_name.trim();
  if (main_host !== undefined) srv.main_host = main_host.trim();
  if (Array.isArray(backup_hosts)) {
    srv.backup_hosts = [0, 1, 2, 3, 4, 5].map((i) => (backup_hosts[i] || '').trim());
  }
  if (is_active !== undefined) srv.is_active = Boolean(is_active);
  if (is_demo !== undefined) srv.is_demo = Boolean(is_demo);
  if (active_host_index !== undefined) srv.active_host_index = Number(active_host_index);
  if (priority !== undefined) srv.priority = Number(priority);

  db.servers[idx] = srv;
  writeDb(db);
  res.json({ success: true, server: srv });
});

app.delete('/api/admin/servers/:id', requireAdmin, (req, res) => {
  const db = readDb();
  db.servers = db.servers.filter((s) => s.id !== Number(req.params.id));
  writeDb(db);
  res.json({ success: true });
});

// فحص فوري لسيرفر محدد وتبديل آلي
app.post('/api/admin/servers/:id/check', requireAdmin, async (req, res) => {
  const updated = await checkServerAndFailover(req.params.id);
  if (!updated) return res.status(404).json({ success: false, message: 'السيرفر غير موجود' });
  res.json({ success: true, server: updated });
});

// محاكاة سقوط/عودة هوست على السيرفر التجريبي لاختبار التبديل الآلي أمام عينك
app.post('/api/admin/servers/:id/simulate-host', requireAdmin, async (req, res) => {
  const db = readDb();
  const server = db.servers.find((s) => s.id === Number(req.params.id));
  if (!server) return res.status(404).json({ success: false, message: 'السيرفر غير موجود' });
  const { host_index, simulated_down } = req.body;
  if (!Array.isArray(server.host_statuses) || server.host_statuses.length === 0) {
    await checkServerAndFailover(server.id);
  }
  const db2 = readDb();
  const srv2 = db2.servers.find((s) => s.id === Number(req.params.id));
  const entry = srv2.host_statuses.find((h) => h.index === Number(host_index));
  if (entry) {
    entry.simulated_down = Boolean(simulated_down);
  }
  writeDb(db2);
  const updated = await checkServerAndFailover(srv2.id);
  res.json({ success: true, server: updated });
});

// فحص جميع السيرفرات
app.post('/api/admin/servers/check-all', requireAdmin, async (req, res) => {
  const updated = await checkAllServers();
  res.json({ success: true, servers: updated });
});

// 3. إدارة أكواد الأكتف (Active Codes)
app.get('/api/admin/codes', requireAdmin, (req, res) => {
  const db = readDb();
  const enriched = db.activation_codes.map((c) => {
    const srv = db.servers.find((s) => s.id === Number(c.server_id));
    return { ...c, server_name: srv ? srv.server_name : 'سيرفر محذوف' };
  });
  res.json({ success: true, codes: enriched });
});

app.post('/api/admin/codes', requireAdmin, (req, res) => {
  const db = readDb();
  const {
    code,
    server_id,
    xtream_username,
    xtream_password,
    customer_name = '',
    max_devices = 1,
    expires_at = null,
    notes = '',
    count = 1
  } = req.body;

  if (!server_id || !xtream_username || !xtream_password) {
    return res.status(400).json({ success: false, message: 'يرجى تحديد السيرفر واسم المستخدم وكلمة المرور للـ Xtream' });
  }

  const created = [];
  const total = Math.min(Math.max(Number(count) || 1, 1), 100);
  for (let i = 0; i < total; i++) {
    const finalCode = total === 1 && code && code.trim() ? code.trim().toUpperCase() : generateActiveCode('DIGI');
    const item = {
      id: nextId(db.activation_codes),
      code: finalCode,
      server_id: Number(server_id),
      xtream_username: xtream_username.trim(),
      xtream_password: xtream_password.trim(),
      customer_name: customer_name.trim(),
      device_id: null,
      max_devices: Number(max_devices) || 1,
      expires_at: expires_at || null,
      status: 'active',
      notes: notes.trim(),
      created_at: new Date().toISOString()
    };
    db.activation_codes.push(item);
    created.push(item);
  }
  writeDb(db);
  res.json({ success: true, created });
});

app.put('/api/admin/codes/:id', requireAdmin, (req, res) => {
  const db = readDb();
  const item = db.activation_codes.find((c) => c.id === Number(req.params.id));
  if (!item) return res.status(404).json({ success: false, message: 'الكود غير موجود' });
  Object.assign(item, req.body);
  writeDb(db);
  res.json({ success: true, code: item });
});

app.post('/api/admin/codes/:id/reset-device', requireAdmin, (req, res) => {
  const db = readDb();
  const item = db.activation_codes.find((c) => c.id === Number(req.params.id));
  if (!item) return res.status(404).json({ success: false, message: 'الكود غير موجود' });
  item.device_id = null;
  writeDb(db);
  res.json({ success: true, code: item });
});

app.delete('/api/admin/codes/:id', requireAdmin, (req, res) => {
  const db = readDb();
  db.activation_codes = db.activation_codes.filter((c) => c.id !== Number(req.params.id));
  writeDb(db);
  res.json({ success: true });
});

// 4. إدارة الفرق والمباريات
app.get('/api/admin/teams', requireAdmin, (req, res) => {
  res.json({ success: true, teams: readDb().teams });
});

app.post('/api/admin/teams', requireAdmin, (req, res) => {
  const db = readDb();
  const { name_ar, name_en, topic_key, league, badge_emoji = '⚽' } = req.body;
  if (!name_ar || !topic_key) return res.status(400).json({ success: false, message: 'اسم الفريق ومفتاح الإشعار مطلوبان' });
  const item = {
    id: nextId(db.teams),
    name_ar: name_ar.trim(),
    name_en: (name_en || name_ar).trim(),
    topic_key: topic_key.trim().toLowerCase().replace(/\s+/g, '_'),
    league: (league || 'بطولة عامة').trim(),
    badge_emoji
  };
  db.teams.push(item);
  writeDb(db);
  res.json({ success: true, team: item });
});

app.delete('/api/admin/teams/:id', requireAdmin, (req, res) => {
  const db = readDb();
  db.teams = db.teams.filter((t) => t.id !== Number(req.params.id));
  writeDb(db);
  res.json({ success: true });
});

app.get('/api/admin/matches', requireAdmin, (req, res) => {
  res.json({ success: true, matches: readDb().matches });
});

app.post('/api/admin/matches', requireAdmin, (req, res) => {
  const db = readDb();
  const m = req.body;
  if (!m.home_team || !m.away_team || !m.match_time) {
    return res.status(400).json({ success: false, message: 'يرجى إدخال الفريقين وموعد المباراة' });
  }
  const item = {
    id: nextId(db.matches),
    home_team: m.home_team.trim(),
    away_team: m.away_team.trim(),
    home_team_topic: m.home_team_topic || 'all',
    away_team_topic: m.away_team_topic || 'all',
    league_name: (m.league_name || 'مباراة اليوم').trim(),
    match_time: m.match_time,
    channel_keyword: (m.channel_keyword || 'SSC 1').trim(),
    status: m.status || 'upcoming',
    score: m.score || '0 - 0',
    is_featured: Boolean(m.is_featured),
    notify_sent: false
  };
  db.matches.unshift(item);
  writeDb(db);
  res.json({ success: true, match: item });
});

app.put('/api/admin/matches/:id', requireAdmin, (req, res) => {
  const db = readDb();
  const match = db.matches.find((m) => m.id === Number(req.params.id));
  if (!match) return res.status(404).json({ success: false, message: 'المباراة غير موجودة' });
  Object.assign(match, req.body);
  writeDb(db);
  res.json({ success: true, match });
});

app.delete('/api/admin/matches/:id', requireAdmin, (req, res) => {
  const db = readDb();
  db.matches = db.matches.filter((m) => m.id !== Number(req.params.id));
  writeDb(db);
  res.json({ success: true });
});

// إرسال إشعار فوري لمباراة محددة (لمشجعي الفريقين أو للكل)
app.post('/api/admin/matches/:id/notify', requireAdmin, async (req, res) => {
  const db = readDb();
  const match = db.matches.find((m) => m.id === Number(req.params.id));
  if (!match) return res.status(404).json({ success: false, message: 'المباراة غير موجودة' });

  const sendToAll = req.body && req.body.target === 'all';
  const topics = sendToAll
    ? ['all']
    : Array.from(new Set([match.home_team_topic, match.away_team_topic].filter(Boolean)));

  const createdNotifs = [];
  for (const topic of topics) {
    const notif = {
      id: nextId(db.notifications),
      title: `⚽ ${match.status === 'live' ? 'مباشر الآن' : 'قريباً'}: ${match.home_team} × ${match.away_team}`,
      body: `${match.league_name} — القناة الناقلة: ${match.channel_keyword}. اضغط للمشاهدة الفورية داخل التطبيق!`,
      target_topic: topic,
      type: 'match',
      channel_keyword: match.channel_keyword,
      action_url: '',
      created_at: new Date().toISOString()
    };
    db.notifications.unshift(notif);
    broadcastInAppNotification(notif);
    await sendFcmNotification({
      title: notif.title,
      body: notif.body,
      target_topic: topic,
      data: { type: 'match', channel_keyword: match.channel_keyword }
    });
    createdNotifs.push(notif);
  }
  match.notify_sent = true;
  writeDb(db);
  res.json({ success: true, notifications: createdNotifs });
});

// 5. إدارة العروض والأحداث المهمة
app.get('/api/admin/offers', requireAdmin, (req, res) => {
  res.json({ success: true, offers: readDb().offers_events });
});

app.post('/api/admin/offers', requireAdmin, (req, res) => {
  const db = readDb();
  const o = req.body;
  if (!o.title) return res.status(400).json({ success: false, message: 'عنوان العرض أو الحدث مطلوب' });
  const item = {
    id: nextId(db.offers_events),
    title: o.title.trim(),
    subtitle: (o.subtitle || '').trim(),
    badge_text: (o.badge_text || 'عرض خاص').trim(),
    category: o.category || 'offer',
    cta_text: (o.cta_text || 'اطلب الآن').trim(),
    cta_url: (o.cta_url || '').trim(),
    is_active: o.is_active !== false
  };
  db.offers_events.unshift(item);
  writeDb(db);
  res.json({ success: true, offer: item });
});

app.delete('/api/admin/offers/:id', requireAdmin, (req, res) => {
  const db = readDb();
  db.offers_events = db.offers_events.filter((o) => o.id !== Number(req.params.id));
  writeDb(db);
  res.json({ success: true });
});

// 6. مركز الإشعارات الفورية
app.get('/api/admin/notifications', requireAdmin, (req, res) => {
  res.json({ success: true, notifications: readDb().notifications });
});

app.post('/api/admin/notifications', requireAdmin, async (req, res) => {
  const db = readDb();
  const { title, body, target_topic = 'all', type = 'offer', channel_keyword = '', action_url = '' } = req.body;
  if (!title || !body) return res.status(400).json({ success: false, message: 'العنوان ونص الإشعار مطلوبان' });

  const notif = {
    id: nextId(db.notifications),
    title: title.trim(),
    body: body.trim(),
    target_topic,
    type,
    channel_keyword: channel_keyword.trim(),
    action_url: action_url.trim(),
    created_at: new Date().toISOString()
  };
  db.notifications.unshift(notif);
  writeDb(db);

  broadcastInAppNotification(notif);
  const fcmRes = await sendFcmNotification({
    title: notif.title,
    body: notif.body,
    target_topic: notif.target_topic,
    data: { type: notif.type, channel_keyword: notif.channel_keyword, action_url: notif.action_url }
  });

  res.json({ success: true, notification: notif, fcm: fcmRes, live_delivered_to: sseClients.size });
});

app.delete('/api/admin/notifications/:id', requireAdmin, (req, res) => {
  const db = readDb();
  db.notifications = db.notifications.filter((n) => n.id !== Number(req.params.id));
  writeDb(db);
  res.json({ success: true });
});

// =========================================================
// مسارات تطبيق العميل DIGIMAX TV PRO (Client APIs)
// =========================================================

// 1. جلب إعدادات التطبيق وقائمة السيرفرات المفعّلة (بدون كشف روابط الهوستات في الشاشة الأولى)
app.get('/api/client/bootstrap', (req, res) => {
  const db = readDb();
  const publicServers = db.servers
    .filter((s) => s.is_active)
    .sort((a, b) => (a.priority || 1) - (b.priority || 1))
    .map((s) => ({
      id: s.id,
      server_name: s.server_name,
      is_demo: Boolean(s.is_demo)
    }));

  res.json({
    success: true,
    app_name: db.settings.app_name,
    allow_user_pass: db.settings.allow_user_pass,
    allow_active_code: db.settings.allow_active_code,
    support_whatsapp: db.settings.support_whatsapp,
    store_url: db.settings.store_url,
    marquee_text: db.settings.marquee_text,
    servers: publicServers,
    teams: db.teams
  });
});

// 2. تسجيل دخول العميل بكود أكتف فقط (Active Code)
app.post('/api/client/login/active-code', (req, res) => {
  const db = readDb();
  if (!db.settings.allow_active_code) {
    return res.status(403).json({ success: false, message: 'الدخول بكود الأكتف معطّل حالياً من الإدارة' });
  }

  const { code, device_id = 'web-device', encrypted = false } = req.body || {};
  if (!code) return res.status(400).json({ success: false, message: 'يرجى إدخال كود التفعيل' });

  const item = db.activation_codes.find((c) => c.code.toUpperCase() === code.trim().toUpperCase());
  if (!item) return res.status(404).json({ success: false, message: 'كود التفعيل غير صحيح' });
  if (item.status === 'banned') return res.status(403).json({ success: false, message: 'هذا الكود موقوف من الإدارة' });
  if (item.expires_at && new Date(item.expires_at) < new Date()) {
    item.status = 'expired';
    writeDb(db);
    return res.status(403).json({ success: false, message: 'انتهت صلاحية هذا الكود' });
  }

  // ربط الكود بالجهاز عند أول استخدام إذا كان الحد جهاز واحد
  if (item.max_devices === 1) {
    if (item.device_id && item.device_id !== device_id) {
      return res.status(403).json({ success: false, message: 'هذا الكود مفعل بالفعل على جهاز آخر' });
    }
    if (!item.device_id) {
      item.device_id = device_id;
      writeDb(db);
    }
  }

  const server = db.servers.find((s) => s.id === Number(item.server_id) && s.is_active);
  if (!server) return res.status(503).json({ success: false, message: 'السيرفر المرتبط بالكود غير متاح حالياً' });

  const sessionData = {
    auth_mode: 'active_code',
    customer_name: item.customer_name || 'عميل DIGIMAX',
    expires_at: item.expires_at,
    server_id: server.id,
    server_name: server.server_name,
    is_demo: Boolean(server.is_demo),
    active_host_index: server.active_host_index,
    hosts: getOrderedHostList(server),
    username: item.xtream_username,
    password: item.xtream_password
  };

  if (encrypted) {
    return res.json({ success: true, encrypted: true, ...encryptPayload(sessionData) });
  }
  return res.json({ success: true, encrypted: false, data: sessionData });
});

// 3. تسجيل دخول العميل باسم مستخدم وكلمة مرور + اختيار السيرفر
app.post('/api/client/login/credentials', (req, res) => {
  const db = readDb();
  if (!db.settings.allow_user_pass) {
    return res.status(403).json({ success: false, message: 'الدخول باسم المستخدم وكلمة المرور معطّل حالياً من الإدارة' });
  }

  const { server_id, username, password, encrypted = false } = req.body || {};
  if (!server_id || !username || !password) {
    return res.status(400).json({ success: false, message: 'يرجى اختيار السيرفر وإدخال اسم المستخدم وكلمة المرور' });
  }

  const server = db.servers.find((s) => s.id === Number(server_id) && s.is_active);
  if (!server) return res.status(404).json({ success: false, message: 'السيرفر المختار غير متوفر' });

  const sessionData = {
    auth_mode: 'credentials',
    customer_name: username.trim(),
    server_id: server.id,
    server_name: server.server_name,
    is_demo: Boolean(server.is_demo),
    active_host_index: server.active_host_index,
    hosts: getOrderedHostList(server),
    username: username.trim(),
    password: password.trim()
  };

  if (encrypted) {
    return res.json({ success: true, encrypted: true, ...encryptPayload(sessionData) });
  }
  return res.json({ success: true, encrypted: false, data: sessionData });
});

// 4. تحديث قائمة الهوستات الحية أثناء المشاهدة (للتبديل الآلي المستمر)
app.get('/api/client/server/:id/hosts', (req, res) => {
  const db = readDb();
  const server = db.servers.find((s) => s.id === Number(req.params.id));
  if (!server) return res.status(404).json({ success: false, message: 'السيرفر غير موجود' });
  res.json({
    success: true,
    server_id: server.id,
    server_name: server.server_name,
    active_host_index: server.active_host_index,
    hosts: getOrderedHostList(server),
    host_statuses: server.host_statuses
  });
});

// 5. جلب المباريات، العروض، والإشعارات (مع ترتيب مباريات الفريق المفضل أولاً)
app.get('/api/client/content', (req, res) => {
  const db = readDb();
  const favTopics = (req.query.topics || '').toString().split(',').map((t) => t.trim()).filter(Boolean);

  const matches = [...db.matches].sort((a, b) => {
    const aFav = favTopics.includes(a.home_team_topic) || favTopics.includes(a.away_team_topic) ? 1 : 0;
    const bFav = favTopics.includes(b.home_team_topic) || favTopics.includes(b.away_team_topic) ? 1 : 0;
    if (aFav !== bFav) return bFav - aFav;
    if (a.status === 'live' && b.status !== 'live') return -1;
    if (b.status === 'live' && a.status !== 'live') return 1;
    return new Date(a.match_time) - new Date(b.match_time);
  });

  const notifications = db.notifications
    .filter((n) => n.target_topic === 'all' || favTopics.includes(n.target_topic))
    .slice(0, 20);

  res.json({
    success: true,
    matches,
    offers: db.offers_events.filter((o) => o.is_active),
    notifications,
    teams: db.teams
  });
});

// 6. وسيط آمن (Xtream API Proxy) لنسخة المتصفح التجريبية + بيانات تجريبية حية ببث HLS مفتوح المصدر
const DEMO_CATALOG = {
  live_categories: [
    { category_id: '1', category_name: 'القنوات الرياضية 4K' },
    { category_id: '2', category_name: 'قنوات الأخبار والوثائقيات' },
    { category_id: '3', category_name: 'قنوات الترفيه والسينما' }
  ],
  live_streams: [
    { stream_id: 101, name: 'SSC 1 HD | 4K', category_id: '1', stream_icon: '', demo_hls: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8' },
    { stream_id: 102, name: 'beIN Sports 1 4K', category_id: '1', stream_icon: '', demo_hls: 'https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_fmp4/master.m3u8' },
    { stream_id: 103, name: 'beIN Sports 2 HD', category_id: '1', stream_icon: '', demo_hls: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8' },
    { stream_id: 104, name: 'SSC Extra 1 HD', category_id: '1', stream_icon: '', demo_hls: 'https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_fmp4/master.m3u8' },
    { stream_id: 105, name: 'الوثائقية HD', category_id: '2', stream_icon: '', demo_hls: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8' },
    { stream_id: 106, name: 'DIGIMAX Cinema VIP', category_id: '3', stream_icon: '', demo_hls: 'https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_fmp4/master.m3u8' }
  ],
  vod_categories: [
    { category_id: '10', category_name: 'أفلام أكشن 4K' },
    { category_id: '11', category_name: 'أفلام خيال علمي ومغامرة' }
  ],
  vod_streams: [
    { stream_id: 201, name: 'Big Buck Bunny (4K Demo)', category_id: '10', rating: '8.9', container_extension: 'm3u8', demo_hls: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8' },
    { stream_id: 202, name: 'Sintel: The Dragon Quest', category_id: '11', rating: '8.4', container_extension: 'm3u8', demo_hls: 'https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_fmp4/master.m3u8' },
    { stream_id: 203, name: 'Tears of Steel (4K Sci-Fi)', category_id: '11', rating: '8.2', container_extension: 'm3u8', demo_hls: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8' }
  ],
  series_categories: [
    { category_id: '20', category_name: 'مسلسلات دراما حصرية' },
    { category_id: '21', category_name: 'مسلسلات وثائقية رياضية' }
  ],
  series: [
    { series_id: 301, name: 'أساطير الملاعب — الموسم الأول', category_id: '21', rating: '9.3', plot: 'وثائقي رياضي يغطي أعظم اللحظات الكروية بجودة 4K.', demo_hls: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8' },
    { series_id: 302, name: 'ملحمة الصحراء — الموسم الثاني', category_id: '20', rating: '8.8', plot: 'دراما مشوقة تعرض حصرياً عبر سيرفرات DIGIMAX.', demo_hls: 'https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_fmp4/master.m3u8' }
  ]
};

app.post('/api/xtream-proxy', async (req, res) => {
  const { host, username, password, action = '', extra = {} } = req.body || {};
  if (!host || !username || !password) {
    return res.status(400).json({ success: false, message: 'بيانات الهوست غير مكتملة' });
  }

  // استجابة فورية للسيرفر التجريبي المدمج (لتجربة التبديل الآلي والمشغل بدون اشتراك خارجي)
  if (host.includes('.digimax-stream.local')) {
    const db = readDb();
    const demoSrv = db.servers.find((s) => s.is_demo);
    if (demoSrv && Array.isArray(demoSrv.host_statuses)) {
      const st = demoSrv.host_statuses.find((h) => h.url === host);
      if (st && st.simulated_down) {
        return res.status(503).json({ success: false, message: 'الهوست متوقف مؤقتاً (محاكاة)' });
      }
    }

    if (!action) {
      return res.json({
        user_info: { username, status: 'Active', auth: 1, exp_date: '1798761599', active_cons: '1', max_connections: '3' },
        server_info: { url: host, port: '443', https_port: '443', server_protocol: 'https' }
      });
    }
    const map = {
      get_live_categories: DEMO_CATALOG.live_categories,
      get_live_streams: DEMO_CATALOG.live_streams,
      get_vod_categories: DEMO_CATALOG.vod_categories,
      get_vod_streams: DEMO_CATALOG.vod_streams,
      get_series_categories: DEMO_CATALOG.series_categories,
      get_series: DEMO_CATALOG.series
    };
    return res.json(map[action] || []);
  }

  // الاتصال المباشر بهوست Xtream Codes الحقيقي
  try {
    const cleanHost = host.replace(/\/+$/, '');
    const params = new URLSearchParams({ username, password });
    if (action) params.append('action', action);
    Object.entries(extra).forEach(([k, v]) => params.append(k, String(v)));

    const url = `${cleanHost}/player_api.php?${params.toString()}`;
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 7000);
    const response = await fetch(url, { signal: controller.signal });
    clearTimeout(timer);
    if (!response.ok) {
      return res.status(response.status).json({ success: false, message: `الهوست أرجع HTTP ${response.status}` });
    }
    const data = await response.json();
    return res.json(data);
  } catch (err) {
    return res.status(502).json({ success: false, message: 'تعذر الاتصال بالهوست: ' + err.message });
  }
});

// =========================================================
// المجدول الآلي لفحص الهوستات (Auto-Failover Cron)
// =========================================================
let failoverTimer = null;
function restartFailoverScheduler() {
  if (failoverTimer) clearInterval(failoverTimer);
  const db = readDb();
  if (!db.settings.auto_failover_enabled) return;
  const intervalMs = Math.max(Number(db.settings.failover_interval_sec) || 120, 15) * 1000;
  failoverTimer = setInterval(async () => {
    try {
      await checkAllServers();
    } catch (e) {
      console.error('Failover scheduler error:', e.message);
    }
  }, intervalMs);
}

app.listen(PORT, '0.0.0.0', () => {
  console.log('====================================================');
  console.log(`👑 DIGIMAX TV PRO Panel & API running on port ${PORT}`);
  console.log(`🔧 لوحة التحكم:        http://localhost:${PORT}/admin`);
  console.log(`📺 تجربة التطبيق الآن: http://localhost:${PORT}/player`);
  console.log(`🔑 بيانات الإدارة:     ${ADMIN_USER} / ${ADMIN_PASS}`);
  console.log(`🎟️  كود أكتف للتجربة:  DIGI-2026-VIP`);
  console.log('====================================================');
  restartFailoverScheduler();
});
