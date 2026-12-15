const { readDb, writeDb } = require('./db');

/**
 * بناء مصفوفة الـ 7 هوستات (الرئيسي + 6 احتياطية)
 */
function getAllHosts(server) {
  const backups = Array.isArray(server.backup_hosts) ? server.backup_hosts : [];
  const padded = [0, 1, 2, 3, 4, 5].map((i) => (backups[i] || '').trim());
  return [
    { index: 0, label: 'الهوست الرئيسي', url: (server.main_host || '').trim() },
    ...padded.map((url, idx) => ({
      index: idx + 1,
      label: `احتياطي ${idx + 1}`,
      url
    }))
  ];
}

/**
 * فحص استجابة هوست واحد (Xtream player_api.php أو استجابة HTTP)
 */
async function probeSingleHost(hostEntry, isDemo, prevStatus) {
  if (!hostEntry.url) {
    return {
      index: hostEntry.index,
      label: hostEntry.label,
      url: '',
      online: false,
      latency_ms: null,
      simulated_down: false,
      note: 'غير مُضاف'
    };
  }

  // للسيرفر التجريبي المدمج: يحترم حالة المحاكاة (Simulated Down) لتتمكن من تجربة التبديل الآلي فوراً
  if (isDemo || hostEntry.url.includes('.digimax-stream.local')) {
    const isSimulatedDown = Boolean(prevStatus && prevStatus.simulated_down);
    return {
      index: hostEntry.index,
      label: hostEntry.label,
      url: hostEntry.url,
      online: !isSimulatedDown,
      latency_ms: isSimulatedDown ? null : (22 + hostEntry.index * 9 + Math.floor(Math.random() * 8)),
      simulated_down: isSimulatedDown,
      note: isSimulatedDown ? 'محاكاة توقف (تم التبديل آلياً)' : 'يعمل بكفاءة (وضع التجربة)'
    };
  }

  // الفحص الحقيقي لهوستات Xtream Codes
  const start = Date.now();
  const cleanUrl = hostEntry.url.replace(/\/+$/, '');
  const testUrl = `${cleanUrl}/player_api.php`;

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 4500);

  try {
    const response = await fetch(testUrl, {
      method: 'GET',
      signal: controller.signal,
      headers: { 'User-Agent': 'DIGIMAX-TV-PRO-HealthCheck/1.0' }
    });
    clearTimeout(timeout);
    const latency = Date.now() - start;
    // أي رد من السيرفر < 500 يعني أن الهوست حي ومستجيب
    const isOnline = response.status >= 200 && response.status < 500;
    return {
      index: hostEntry.index,
      label: hostEntry.label,
      url: cleanUrl,
      online: isOnline,
      latency_ms: latency,
      simulated_down: false,
      note: isOnline ? `متصل (HTTP ${response.status})` : `خطأ خادم (HTTP ${response.status})`
    };
  } catch (err) {
    clearTimeout(timeout);
    return {
      index: hostEntry.index,
      label: hostEntry.label,
      url: cleanUrl,
      online: false,
      latency_ms: null,
      simulated_down: false,
      note: err.name === 'AbortError' ? 'انتهت مهلة الاتصال (Timeout)' : 'تعذر الوصول للهوست'
    };
  }
}

/**
 * فحص سيرفر محدد وتطبيق التبديل الآلي بين الهوست الرئيسي والـ 6 احتياطية
 */
async function checkServerAndFailover(serverId) {
  const db = readDb();
  const server = db.servers.find((s) => s.id === Number(serverId));
  if (!server) return null;

  const hosts = getAllHosts(server);
  const oldStatuses = Array.isArray(server.host_statuses) ? server.host_statuses : [];

  const results = [];
  for (const h of hosts) {
    const prev = oldStatuses.find((x) => x.index === h.index);
    const res = await probeSingleHost(h, server.is_demo, prev);
    results.push(res);
  }

  server.host_statuses = results;
  server.last_checked_at = new Date().toISOString();

  // منطق الربط والتبديل الآلي (Auto-Failover)
  if (db.settings.auto_failover_enabled) {
    const currentStatus = results.find((r) => r.index === server.active_host_index);
    const mainStatus = results[0];

    if (db.settings.auto_recover_main_host && mainStatus && mainStatus.online && mainStatus.url) {
      // العودة التلقائية للهوست الرئيسي بمجرد تعافيه
      server.active_host_index = 0;
    } else if (!currentStatus || !currentStatus.online || !currentStatus.url) {
      // البحث عن أول هوست احتياطي سليم بالترتيب (1 ثم 2 ... حتى 6)
      const firstHealthy = results.find((r) => r.online && r.url);
      if (firstHealthy) {
        server.active_host_index = firstHealthy.index;
      }
    }
  }

  writeDb(db);
  return server;
}

/**
 * فحص جميع السيرفرات المفعّلة آلياً
 */
async function checkAllServers() {
  const db = readDb();
  const updated = [];
  for (const srv of db.servers) {
    if (srv.is_active) {
      const res = await checkServerAndFailover(srv.id);
      if (res) updated.push(res);
    }
  }
  return updated;
}

/**
 * استرجاع قائمة الهوستات المرتبة بحيث يكون الهوست العامل أولاً ثم بقية الهوستات
 */
function getOrderedHostList(server) {
  const hosts = getAllHosts(server).filter((h) => h.url);
  const active = hosts.find((h) => h.index === server.active_host_index);
  const others = hosts.filter((h) => h.index !== server.active_host_index);
  return active ? [active.url, ...others.map((o) => o.url)] : hosts.map((h) => h.url);
}

module.exports = {
  getAllHosts,
  checkServerAndFailover,
  checkAllServers,
  getOrderedHostList
};
