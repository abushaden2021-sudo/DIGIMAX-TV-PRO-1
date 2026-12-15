/**
 * خدمة إرسال إشعارات Firebase Cloud Messaging (FCM)
 * تعمل تلقائياً عند إضافة مفتاح FCM_SERVER_KEY في ملف .env
 * وتعمل بالتوازي مع نظام الإشعارات الفورية داخل التطبيق (In-App SSE/Polling)
 */
async function sendFcmNotification({ title, body, target_topic = 'all', data = {} }) {
  const serverKey = process.env.FCM_SERVER_KEY;
  if (!serverKey) {
    return {
      fcm_sent: false,
      mode: 'in-app-only',
      note: 'تم الإرسال داخل التطبيق فوراً. لتفعيل إشعارات النظام الخارجية أضف FCM_SERVER_KEY في .env'
    };
  }

  try {
    const toTopic = target_topic === 'all' ? '/topics/all_users' : `/topics/${target_topic}`;
    const response = await fetch('https://fcm.googleapis.com/fcm/send', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `key=${serverKey}`
      },
      body: JSON.stringify({
        to: toTopic,
        notification: { title, body, sound: 'default' },
        data
      })
    });
    const result = await response.json();
    return { fcm_sent: response.ok, mode: 'fcm+in-app', result };
  } catch (err) {
    return { fcm_sent: false, mode: 'in-app-only', error: err.message };
  }
}

module.exports = { sendFcmNotification };
