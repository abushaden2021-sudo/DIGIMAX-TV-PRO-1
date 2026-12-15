import 'dart:convert';
import 'package:encrypt/encrypt.dart' as enc;
import '../config/app_config.dart';

class CryptoHelper {
  /// فك تشفير بيانات السيرفر والـ 7 هوستات القادمة من لوحة التحكم بـ AES-256-CBC
  static Map<String, dynamic> decryptPanelPayload(String ivBase64, String encryptedBase64) {
    final keyStr = AppConfig.aesSecretKey.padRight(32, '0').substring(0, 32);
    final key = enc.Key.fromUtf8(keyStr);
    final iv = enc.IV.fromBase64(ivBase64);
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
    final decryptedText = encrypter.decrypt64(encryptedBase64, iv: iv);
    return jsonDecode(decryptedText) as Map<String, dynamic>;
  }
}
