import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../models/models.dart';
import 'crypto_helper.dart';

class PanelApiService {
  static Future<Map<String, dynamic>> fetchBootstrap() async {
    final res = await http
        .get(Uri.parse('${AppConfig.panelBaseUrl}/api/client/bootstrap'))
        .timeout(const Duration(seconds: 8));
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  /// تسجيل الدخول بكود أكتف فقط (مع تشفير AES-256)
  static Future<ClientSession> loginWithActiveCode(String code, String deviceId) async {
    final res = await http.post(
      Uri.parse('${AppConfig.panelBaseUrl}/api/client/login/active-code'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'code': code.trim(), 'device_id': deviceId, 'encrypted': true}),
    );
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (body['success'] != true) {
      throw Exception(body['message'] ?? 'فشل التحقق من كود التفعيل');
    }
    final data = body['encrypted'] == true
        ? CryptoHelper.decryptPanelPayload(body['iv'], body['payload'])
        : body['data'] as Map<String, dynamic>;
    return ClientSession.fromJson(data);
  }

  /// تسجيل الدخول باسم المستخدم وكلمة المرور + اختيار السيرفر بالاسم
  static Future<ClientSession> loginWithCredentials(int serverId, String username, String password) async {
    final res = await http.post(
      Uri.parse('${AppConfig.panelBaseUrl}/api/client/login/credentials'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'server_id': serverId,
        'username': username.trim(),
        'password': password.trim(),
        'encrypted': true,
      }),
    );
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (body['success'] != true) {
      throw Exception(body['message'] ?? 'بيانات الدخول غير صحيحة');
    }
    final data = body['encrypted'] == true
        ? CryptoHelper.decryptPanelPayload(body['iv'], body['payload'])
        : body['data'] as Map<String, dynamic>;
    return ClientSession.fromJson(data);
  }

  /// جلب أحدث ترتيب للهوستات من اللوحة (للتبديل الآلي المستمر)
  static Future<List<String>> fetchLatestHosts(int serverId) async {
    final res = await http.get(Uri.parse('${AppConfig.panelBaseUrl}/api/client/server/$serverId/hosts'));
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (body['success'] == true) {
      return (body['hosts'] as List? ?? []).map((e) => e.toString()).toList();
    }
    return [];
  }

  /// جلب جدول المباريات والعروض والإشعارات مرتبة حسب الفريق المفضل
  static Future<Map<String, dynamic>> fetchContent(List<String> favoriteTopics) async {
    final topics = Uri.encodeComponent(favoriteTopics.join(','));
    final res = await http.get(Uri.parse('${AppConfig.panelBaseUrl}/api/client/content?topics=$topics'));
    return jsonDecode(res.body) as Map<String, dynamic>;
  }
}
