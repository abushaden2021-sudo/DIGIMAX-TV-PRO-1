import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../models/models.dart';
import 'host_failover_engine.dart';

/// الهوست هو المسؤول المباشر عن جلب البث المباشر والأفلام والمسلسلات
class XtreamService {
  static Future<List<XtreamStreamItem>> _fetchAction(ClientSession session, String action) async {
    Future<List<XtreamStreamItem>> attempt() async {
      final host = session.activeHost.replaceAll(RegExp(r'/+$'), '');
      http.Response res;
      if (session.isDemo || host.contains('.digimax-stream.local')) {
        res = await http.post(
          Uri.parse('${AppConfig.panelBaseUrl}/api/xtream-proxy'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'host': host,
            'username': session.username,
            'password': session.password,
            'action': action,
          }),
        );
      } else {
        final uri = Uri.parse(
          '$host/player_api.php?username=${session.username}&password=${session.password}&action=$action',
        );
        res = await http.get(uri).timeout(const Duration(seconds: 8));
      }

      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final list = jsonDecode(res.body);
      if (list is! List) return [];
      return list.map((e) => XtreamStreamItem.fromJson(e as Map<String, dynamic>)).toList();
    }

    try {
      return await attempt();
    } catch (_) {
      // في حال فشل الهوست فجأة -> تبديل آلي فوري لأول هوست احتياطي سليم وإعادة المحاولة
      final recovered = await HostFailoverEngine.resolveWorkingHost(session, refreshFromPanel: true);
      if (recovered != null) {
        return await attempt();
      }
      rethrow;
    }
  }

  static Future<List<XtreamStreamItem>> getLiveStreams(ClientSession session) =>
      _fetchAction(session, 'get_live_streams');

  static Future<List<XtreamStreamItem>> getVodStreams(ClientSession session) =>
      _fetchAction(session, 'get_vod_streams');

  static Future<List<XtreamStreamItem>> getSeries(ClientSession session) =>
      _fetchAction(session, 'get_series');

  static String buildStreamUrl(ClientSession session, XtreamStreamItem item, String kind) {
    if (item.demoHls != null && item.demoHls!.isNotEmpty) return item.demoHls!;
    final host = session.activeHost.replaceAll(RegExp(r'/+$'), '');
    if (kind == 'live') {
      return '$host/live/${session.username}/${session.password}/${item.streamId}.m3u8';
    }
    return '$host/movie/${session.username}/${session.password}/${item.streamId}.${item.containerExtension}';
  }
}
