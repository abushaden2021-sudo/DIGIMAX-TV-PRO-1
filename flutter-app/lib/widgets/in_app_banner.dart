import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../models/models.dart';

class InAppNotificationBanner extends StatelessWidget {
  final InAppNotificationItem notification;
  final VoidCallback onClose;
  final VoidCallback? onWatchNow;

  const InAppNotificationBanner({
    super.key,
    required this.notification,
    required this.onClose,
    this.onWatchNow,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        margin: const EdgeInsets.all(14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [AppConfig.navyCard, AppConfig.navyBg]),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppConfig.goldAccent, width: 1.8),
          boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 20)],
        ),
        child: Row(
          children: [
            const Icon(Icons.notifications_active, color: AppConfig.orangeAccent, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(notification.title,
                      style: const TextStyle(color: AppConfig.goldLight, fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 3),
                  Text(notification.body, style: const TextStyle(color: Colors.white, fontSize: 12)),
                ],
              ),
            ),
            if (notification.channelKeyword.isNotEmpty && onWatchNow != null)
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppConfig.orangeAccent),
                onPressed: onWatchNow,
                child: const Text('شاهد الآن', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            IconButton(onPressed: onClose, icon: const Icon(Icons.close, color: Colors.white70)),
          ],
        ),
      ),
    );
  }
}
