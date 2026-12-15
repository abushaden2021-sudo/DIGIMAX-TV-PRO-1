import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../models/models.dart';
import 'panel_api_service.dart';

/// محرك الربط والتبديل الآلي بين الهوست الرئيسي والـ 6 هوستات الاحتياطية داخل التطبيق
class HostFailoverEngine {
  static Future<String?> resolveWorkingHost(ClientSession session, {bool refreshFromPanel = false}) async {
    List<String> candidates = List<String>.from(session.hosts);

    if (refreshFromPanel) {
      try {
        final latest = await PanelApiService.fetchLatestHosts(session.serverId);
        if (latest.isNotEmpty) candidates = latest;
      } catch (_) {}
    }

    for (final rawHost in candidates) {
      final host = rawHost.trim().replaceAll(RegExp(r'/+$'), '');
      if (host.isEmpty) continue;

      try {
        if (session.isDemo || host.contains('.digimax-stream.local')) {
          final res = await http
              .post(
                Uri.parse('${AppConfig.panelBaseUrl}/api/xtream-proxy'),
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'host': host,
                  'username': session.username,
                  'password': session.password,
                }),
              )
              .timeout(const Duration(seconds: 4));
          if (res.statusCode == 200 && res.body.contains('"auth":1')) {
            session.activeHost = host;
            return host;
          }
          continue;
        }

        // فحص مباشر لهوست Xtream الحقيقي (بدون المرور على لوحة التحكم)
        final uri = Uri.parse('$host/player_api.php?username=${session.username}&password=${session.password}');
        final res = await http.get(uri).timeout(const Duration(seconds: 4));
        if (res.statusCode == 200 && res.body.contains('"auth":1')) {
          session.activeHost = host;
          return host;
        }
      } catch (_) {
        // الهوست ساقط أو محجوب -> الانتقال تلقائياً للهوست الاحتياطي التالي
        continue;
      }
    }
    return null;
  }
}
