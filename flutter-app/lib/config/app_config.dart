import 'package:flutter/material.dart';

class AppConfig {
  /// رابط لوحة التحكم المستقلة
  /// يُمرَّر تلقائياً أثناء بناء الـ APK عبر GitHub Actions (--dart-define=PANEL_URL=...)
  /// أو يمكنك تعديل القيمة الافتراضية أدناه مباشرة
  static const String panelBaseUrl = String.fromEnvironment(
    'PANEL_URL',
    defaultValue: 'http://10.0.2.2:3000',
  );

  /// مفتاح التشفير المطابق لملف .env في لوحة التحكم (32 حرف لـ AES-256)
  static const String aesSecretKey = String.fromEnvironment(
    'AES_KEY',
    defaultValue: 'DIGIMAX_TV_PRO_SECRET_KEY_32BYTE',
  );

  // الهوية البصرية لـ DIGIMAX TV PRO
  static const Color navyBg = Color(0xFF050914);
  static const Color navyCard = Color(0xFF111C3A);
  static const Color navyLight = Color(0xFF1A284F);
  static const Color orangeAccent = Color(0xFFFF6B00);
  static const Color goldAccent = Color(0xFFD4AF37);
  static const Color goldLight = Color(0xFFF5D76E);
  static const Color textWhite = Color(0xFFF8FAFC);
  static const Color textMuted = Color(0xFF94A3B8);
}
