import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import '../services/notification_service.dart';

class FavoriteTeamScreen extends StatefulWidget {
  final List<TeamItem> teams;
  final List<String> initialSelected;

  const FavoriteTeamScreen({super.key, required this.teams, required this.initialSelected});

  @override
  State<FavoriteTeamScreen> createState() => _FavoriteTeamScreenState();
}

class _FavoriteTeamScreenState extends State<FavoriteTeamScreen> {
  late Set<String> selected;

  @override
  void initState() {
    super.initState();
    selected = Set<String>.from(widget.initialSelected);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConfig.navyBg,
      appBar: AppBar(
        backgroundColor: AppConfig.navyCard,
        title: const Text('اختر فريقك المفضل لتنبيهات المباريات', style: TextStyle(color: AppConfig.goldLight)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 190,
                  childAspectRatio: 1.35,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: widget.teams.length,
                itemBuilder: (_, i) {
                  final team = widget.teams[i];
                  final isSel = selected.contains(team.topicKey);
                  return InkWell(
                    onTap: () => setState(() {
                      if (isSel) selected.remove(team.topicKey);
                      else selected.add(team.topicKey);
                    }),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isSel ? AppConfig.orangeAccent.withOpacity(0.24) : AppConfig.navyCard,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSel ? AppConfig.goldAccent : Colors.white12,
                          width: isSel ? 2 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(team.badgeEmoji, style: const TextStyle(fontSize: 26)),
                          const SizedBox(height: 6),
                          Text(team.nameAr, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                          Text(team.league, style: const TextStyle(color: AppConfig.textMuted, fontSize: 11), overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppConfig.orangeAccent),
                onPressed: () async {
                  await NotificationService.saveFavoriteTopics(selected.toList());
                  if (mounted) Navigator.pop(context, selected.toList());
                },
                child: const Text('حفظ الفرق المفضلة وتفعيل التنبيهات', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            )
          ],
        ),
      ),
    );
  }
}
