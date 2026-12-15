import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import '../services/panel_api_service.dart';
import '../services/host_failover_engine.dart';
import 'home_dashboard_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool isCodeMode = true;
  bool allowCode = true;
  bool allowCreds = true;
  bool loading = false;
  String? errorMsg;

  List<PublicServerInfo> servers = [];
  int? selectedServerId;

  final codeCtrl = TextEditingController(text: 'DIGI-2026-VIP');
  final userCtrl = TextEditingController(text: 'demo_user');
  final passCtrl = TextEditingController(text: 'demo_pass');

  @override
  void initState() {
    super.initState();
    _loadBootstrap();
  }

  Future<void> _loadBootstrap() async {
    try {
      final data = await PanelApiService.fetchBootstrap();
      final list = (data['servers'] as List? ?? []).map((e) => PublicServerInfo.fromJson(e)).toList();
      setState(() {
        allowCode = data['allow_active_code'] != false;
        allowCreds = data['allow_user_pass'] != false;
        if (!allowCode && allowCreds) isCodeMode = false;
        servers = list;
        if (list.isNotEmpty) selectedServerId = list.first.id;
      });
    } catch (e) {
      setState(() => errorMsg = 'تعذر الاتصال بلوحة التحكم: تأكد من تشغيل السيرفر وضبط panelBaseUrl');
    }
  }

  Future<void> _submit() async {
    setState(() {
      loading = true;
      errorMsg = null;
    });
    try {
      ClientSession session;
      if (isCodeMode) {
        session = await PanelApiService.loginWithActiveCode(codeCtrl.text, 'flutter-tv-device');
      } else {
        if (selectedServerId == null) throw Exception('اختر السيرفر أولاً');
        session = await PanelApiService.loginWithCredentials(selectedServerId!, userCtrl.text, passCtrl.text);
      }

      // تشغيل محرك الربط الآلي لاختيار الهوست العامل من بين الـ 7 هوستات
      final working = await HostFailoverEngine.resolveWorkingHost(session);
      if (working == null) {
        throw Exception('جميع الهوستات المرتبطة بالسيرفر غير متاحة حالياً');
      }

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => HomeDashboardScreen(session: session)),
      );
    } catch (e) {
      setState(() => errorMsg = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConfig.navyBg,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 460),
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: AppConfig.navyCard,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppConfig.goldAccent.withOpacity(0.45)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.workspace_premium, color: AppConfig.goldLight, size: 52),
                const SizedBox(height: 8),
                RichText(
                  text: const TextSpan(
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white),
                    children: [
                      TextSpan(text: 'DIGIMAX '),
                      TextSpan(text: 'TV PRO', style: TextStyle(color: AppConfig.orangeAccent)),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                const Text('مشغل البث الذكي متعدد الهوستات الاحتياطية', style: TextStyle(color: AppConfig.goldLight, fontSize: 13)),
                const SizedBox(height: 22),

                if (allowCode && allowCreds)
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isCodeMode ? AppConfig.orangeAccent : AppConfig.navyBg,
                          ),
                          onPressed: () => setState(() => isCodeMode = true),
                          child: const Text('كود أكتف فقط', style: TextStyle(color: Colors.white)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: !isCodeMode ? AppConfig.orangeAccent : AppConfig.navyBg,
                          ),
                          onPressed: () => setState(() => isCodeMode = false),
                          child: const Text('مستخدم وباسورد', style: TextStyle(color: Colors.white)),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 18),

                if (isCodeMode) ...[
                  TextField(
                    controller: codeCtrl,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.5),
                    decoration: _inputDec('أدخل كود التفعيل (Active Code)'),
                  ),
                ] else ...[
                  DropdownButtonFormField<int>(
                    value: selectedServerId,
                    dropdownColor: AppConfig.navyBg,
                    style: const TextStyle(color: Colors.white),
                    decoration: _inputDec('اختر السيرفر'),
                    items: servers
                        .map((s) => DropdownMenuItem(value: s.id, child: Text(s.serverName)))
                        .toList(),
                    onChanged: (v) => setState(() => selectedServerId = v),
                  ),
                  const SizedBox(height: 12),
                  TextField(controller: userCtrl, style: const TextStyle(color: Colors.white), decoration: _inputDec('اسم المستخدم')),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    style: const TextStyle(color: Colors.white),
                    decoration: _inputDec('كلمة المرور'),
                  ),
                ],
                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppConfig.orangeAccent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: loading ? null : _submit,
                    child: loading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text('دخول وتفعيل الاتصال الآلي', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                ),

                if (errorMsg != null) ...[
                  const SizedBox(height: 14),
                  Text(errorMsg!, style: const TextStyle(color: Colors.redAccent, fontSize: 13), textAlign: TextAlign.center),
                ]
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDec(String label) => InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: AppConfig.textMuted),
        filled: true,
        fillColor: AppConfig.navyBg,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );
}
