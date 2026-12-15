import 'dart:async';
import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import '../services/panel_api_service.dart';
import '../services/xtream_service.dart';
import '../services/notification_service.dart';
import '../widgets/in_app_banner.dart';
import 'favorite_team_screen.dart';
import 'player_screen.dart';

class HomeDashboardScreen extends StatefulWidget {
  final ClientSession session;

  const HomeDashboardScreen({super.key, required this.session});

  @override
  State<HomeDashboardScreen> createState() => _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends State<HomeDashboardScreen> {
  int tabIndex = 0;
  List<String> favTopics = [];
  List<TeamItem> teams = [];
  List<MatchItem> matches = [];
  List<OfferItem> offers = [];
  List<XtreamStreamItem> liveStreams = [];
  List<XtreamStreamItem> vodStreams = [];
  List<XtreamStreamItem> seriesList = [];
  InAppNotificationItem? activeBanner;
  StreamSubscription? _notifSub;

  @override
  void initState() {
    super.initState();
    _loadAll();
    _notifSub = NotificationService.onNotification.listen((notif) {
      if (mounted) setState(() => activeBanner = notif);
    });
  }

  @override
  void dispose() {
    _notifSub?.cancel();
    super.dispose();
  }

  Future<void> _loadAll() async {
    favTopics = await NotificationService.getFavoriteTopics();
    NotificationService.startLiveInAppStream(favTopics);

    final content = await PanelApiService.fetchContent(favTopics);
    final live = await XtreamService.getLiveStreams(widget.session);
    final vod = await XtreamService.getVodStreams(widget.session);
    final ser = await XtreamService.getSeries(widget.session);

    if (!mounted) return;
    setState(() {
      teams = (content['teams'] as List? ?? []).map((e) => TeamItem.fromJson(e)).toList();
      matches = (content['matches'] as List? ?? []).map((e) => MatchItem.fromJson(e)).toList();
      offers = (content['offers'] as List? ?? []).map((e) => OfferItem.fromJson(e)).toList();
      liveStreams = live;
      vodStreams = vod;
      seriesList = ser;
    });
  }

  void _watchByKeyword(String keyword) {
    final found = liveStreams.firstWhere(
      (s) => s.name.toLowerCase().contains(keyword.toLowerCase()),
      orElse: () => liveStreams.first,
    );
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PlayerScreen(session: widget.session, item: found, kind: 'live')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConfig.navyBg,
      appBar: AppBar(
        backgroundColor: AppConfig.navyCard,
        title: Text('DIGIMAX TV PRO • ${widget.session.serverName}', style: const TextStyle(color: AppConfig.goldLight, fontSize: 16)),
        actions: [
          IconButton(
            tooltip: 'اختيار الفريق المفضل',
            icon: const Icon(Icons.star, color: AppConfig.goldAccent),
            onPressed: () async {
              final res = await Navigator.push<List<String>>(
                context,
                MaterialPageRoute(builder: (_) => FavoriteTeamScreen(teams: teams, initialSelected: favTopics)),
              );
              if (res != null) _loadAll();
            },
          )
        ],
      ),
      body: Stack(
        children: [
          IndexedStack(
            index: tabIndex,
            children: [
              _buildHomeTab(),
              _buildMediaGrid(liveStreams, 'live', Icons.live_tv),
              _buildMediaGrid(vodStreams, 'movie', Icons.movie),
              _buildMediaGrid(seriesList, 'series', Icons.video_library),
              _buildMatchesList(),
            ],
          ),
          if (activeBanner != null)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: InAppNotificationBanner(
                notification: activeBanner!,
                onClose: () => setState(() => activeBanner = null),
                onWatchNow: activeBanner!.channelKeyword.isNotEmpty
                    ? () {
                        final kw = activeBanner!.channelKeyword;
                        setState(() => activeBanner = null);
                        _watchByKeyword(kw);
                      }
                    : null,
              ),
            ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: AppConfig.navyCard,
        selectedItemColor: AppConfig.orangeAccent,
        unselectedItemColor: AppConfig.textMuted,
        type: BottomNavigationBarType.fixed,
        currentIndex: tabIndex,
        onTap: (i) => setState(() => tabIndex = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'الرئيسية'),
          BottomNavigationBarItem(icon: Icon(Icons.live_tv), label: 'مباشر'),
          BottomNavigationBarItem(icon: Icon(Icons.movie), label: 'أفلام'),
          BottomNavigationBarItem(icon: Icon(Icons.video_library), label: 'مسلسلات'),
          BottomNavigationBarItem(icon: Icon(Icons.sports_soccer), label: 'المباريات'),
        ],
      ),
    );
  }

  Widget _buildHomeTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppConfig.navyCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.greenAccent.withOpacity(0.4)),
          ),
          child: Text('الهوست العامل حالياً: ${widget.session.activeHost}', style: const TextStyle(color: Colors.greenAccent, fontSize: 12)),
        ),
        const SizedBox(height: 16),
        const Text('🔥 العروض والأحداث المهمة', style: TextStyle(color: AppConfig.goldLight, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        ...offers.map((o) => Card(
              color: AppConfig.navyCard,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: AppConfig.goldAccent)),
              child: ListTile(
                title: Text(o.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                subtitle: Text(o.subtitle, style: const TextStyle(color: AppConfig.textMuted)),
                trailing: Chip(label: Text(o.badgeText), backgroundColor: AppConfig.orangeAccent),
              ),
            )),
        const SizedBox(height: 16),
        const Text('⚽ أبرز المباريات (فريقك المفضل أولاً)', style: TextStyle(color: AppConfig.goldLight, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        ...matches.take(3).map(_matchCard),
      ],
    );
  }

  Widget _buildMatchesList() => ListView(padding: const EdgeInsets.all(16), children: matches.map(_matchCard).toList());

  Widget _matchCard(MatchItem m) {
    final isFav = favTopics.contains(m.homeTopic) || favTopics.contains(m.awayTopic);
    return Card(
      color: AppConfig.navyCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: isFav ? AppConfig.goldAccent : Colors.white12, width: isFav ? 1.8 : 1),
      ),
      child: ListTile(
        title: Text('${m.homeTeam} × ${m.awayTeam}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        subtitle: Text('${m.leagueName} • القناة: ${m.channelKeyword}', style: const TextStyle(color: AppConfig.textMuted, fontSize: 12)),
        trailing: ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AppConfig.orangeAccent),
          onPressed: () => _watchByKeyword(m.channelKeyword),
          child: const Text('شاهد', style: TextStyle(color: Colors.white)),
        ),
      ),
    );
  }

  Widget _buildMediaGrid(List<XtreamStreamItem> items, String kind, IconData icon) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        childAspectRatio: 1.35,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final item = items[i];
        return InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => PlayerScreen(session: widget.session, item: item, kind: kind)),
          ),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppConfig.navyCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: AppConfig.orangeAccent, size: 32),
                const SizedBox(height: 8),
                Text(item.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold), textAlign: TextAlign.center, maxLines: 2),
              ],
            ),
          ),
        );
      },
    );
  }
}
