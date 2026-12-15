import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../models/models.dart';

/// إدارة الفرق المفضلة والاستماع الحي للإشعارات داخل التطبيق (SSE + FCM Topics)
class NotificationService {
  static const _favKey = 'digimax_favorite_topics';
  static http.Client? _sseClient;
  static final StreamController<InAppNotificationItem> _notifController =
      StreamController<InAppNotificationItem>.broadcast();

  static Stream<InAppNotificationItem> get onNotification => _notifController.stream;

  static Future<List<String>> getFavoriteTopics() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_favKey) ?? ['team_alhilal'];
  }

  static Future<void> saveFavoriteTopics(List<String> topics) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_favKey, topics);
    // ملاحظة: عند تفعيل Firebase قم بالاشتراك في المواضيع عبر:
    // for (final t in topics) await FirebaseMessaging.instance.subscribeToTopic(t);
    await startLiveInAppStream(topics);
  }

  /// الاتصال المباشر ببث الإشعارات داخل التطبيق (يعمل حتى على Android TV بدون خدمات Google)
  static Future<void> startLiveInAppStream(List<String> topics) async {
    _sseClient?.close();
    _sseClient = http.Client();
    final url = Uri.parse(
      '${AppConfig.panelBaseUrl}/api/client/notifications/stream?topics=${Uri.encodeComponent(topics.join(','))}',
    );
    try {
      final request = http.Request('GET', url);
      final response = await _sseClient!.send(request);
      response.stream.transform(utf8.decoder).transform(const LineSplitter()).listen((line) {
        if (line.startsWith('data:')) {
          final raw = line.substring(5).trim();
          try {
            final parsed = jsonDecode(raw) as Map<String, dynamic>;
            if (parsed['event'] == 'notification' && parsed['notification'] != null) {
              _notifController.add(InAppNotificationItem.fromJson(parsed['notification']));
            }
          } catch (_) {}
        }
      }, onError: (_) {});
    } catch (_) {}
  }
}
