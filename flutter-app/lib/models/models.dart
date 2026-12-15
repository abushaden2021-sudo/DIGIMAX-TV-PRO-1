class PublicServerInfo {
  final int id;
  final String serverName;
  final bool isDemo;

  PublicServerInfo({required this.id, required this.serverName, required this.isDemo});

  factory PublicServerInfo.fromJson(Map<String, dynamic> j) => PublicServerInfo(
        id: j['id'] ?? 0,
        serverName: j['server_name'] ?? '',
        isDemo: j['is_demo'] == true,
      );
}

class ClientSession {
  final String authMode;
  final String customerName;
  final int serverId;
  final String serverName;
  final bool isDemo;
  final List<String> hosts; // [الهوست العامل أولاً ثم الرئيسي والـ 6 احتياطية]
  final String username;
  final String password;
  String activeHost;

  ClientSession({
    required this.authMode,
    required this.customerName,
    required this.serverId,
    required this.serverName,
    required this.isDemo,
    required this.hosts,
    required this.username,
    required this.password,
    this.activeHost = '',
  });

  factory ClientSession.fromJson(Map<String, dynamic> j) {
    final hostList = (j['hosts'] as List? ?? []).map((e) => e.toString()).toList();
    return ClientSession(
      authMode: j['auth_mode'] ?? 'active_code',
      customerName: j['customer_name'] ?? 'عميل DIGIMAX',
      serverId: j['server_id'] ?? 0,
      serverName: j['server_name'] ?? '',
      isDemo: j['is_demo'] == true,
      hosts: hostList,
      username: j['username'] ?? '',
      password: j['password'] ?? '',
      activeHost: hostList.isNotEmpty ? hostList.first : '',
    );
  }
}

class TeamItem {
  final int id;
  final String nameAr;
  final String topicKey;
  final String league;
  final String badgeEmoji;

  TeamItem({
    required this.id,
    required this.nameAr,
    required this.topicKey,
    required this.league,
    required this.badgeEmoji,
  });

  factory TeamItem.fromJson(Map<String, dynamic> j) => TeamItem(
        id: j['id'] ?? 0,
        nameAr: j['name_ar'] ?? '',
        topicKey: j['topic_key'] ?? '',
        league: j['league'] ?? '',
        badgeEmoji: j['badge_emoji'] ?? '⚽',
      );
}

class MatchItem {
  final int id;
  final String homeTeam;
  final String awayTeam;
  final String homeTopic;
  final String awayTopic;
  final String leagueName;
  final String matchTime;
  final String channelKeyword;
  final String status;
  final String score;

  MatchItem({
    required this.id,
    required this.homeTeam,
    required this.awayTeam,
    required this.homeTopic,
    required this.awayTopic,
    required this.leagueName,
    required this.matchTime,
    required this.channelKeyword,
    required this.status,
    required this.score,
  });

  factory MatchItem.fromJson(Map<String, dynamic> j) => MatchItem(
        id: j['id'] ?? 0,
        homeTeam: j['home_team'] ?? '',
        awayTeam: j['away_team'] ?? '',
        homeTopic: j['home_team_topic'] ?? '',
        awayTopic: j['away_team_topic'] ?? '',
        leagueName: j['league_name'] ?? '',
        matchTime: j['match_time'] ?? '',
        channelKeyword: j['channel_keyword'] ?? '',
        status: j['status'] ?? 'upcoming',
        score: j['score'] ?? '0 - 0',
      );
}

class OfferItem {
  final int id;
  final String title;
  final String subtitle;
  final String badgeText;
  final String ctaText;
  final String ctaUrl;

  OfferItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.ctaText,
    required this.ctaUrl,
  });

  factory OfferItem.fromJson(Map<String, dynamic> j) => OfferItem(
        id: j['id'] ?? 0,
        title: j['title'] ?? '',
        subtitle: j['subtitle'] ?? '',
        badgeText: j['badge_text'] ?? 'عرض خاص',
        ctaText: j['cta_text'] ?? 'اطلب الآن',
        ctaUrl: j['cta_url'] ?? '',
      );
}

class InAppNotificationItem {
  final int id;
  final String title;
  final String body;
  final String targetTopic;
  final String type;
  final String channelKeyword;

  InAppNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.targetTopic,
    required this.type,
    required this.channelKeyword,
  });

  factory InAppNotificationItem.fromJson(Map<String, dynamic> j) => InAppNotificationItem(
        id: j['id'] ?? 0,
        title: j['title'] ?? '',
        body: j['body'] ?? '',
        targetTopic: j['target_topic'] ?? 'all',
        type: j['type'] ?? 'match',
        channelKeyword: j['channel_keyword'] ?? '',
      );
}

class XtreamStreamItem {
  final dynamic streamId;
  final String name;
  final String categoryId;
  final String streamIcon;
  final String containerExtension;
  final String? demoHls;
  final String rating;

  XtreamStreamItem({
    required this.streamId,
    required this.name,
    required this.categoryId,
    this.streamIcon = '',
    this.containerExtension = 'mp4',
    this.demoHls,
    this.rating = '',
  });

  factory XtreamStreamItem.fromJson(Map<String, dynamic> j) => XtreamStreamItem(
        streamId: j['stream_id'] ?? j['series_id'] ?? 0,
        name: (j['name'] ?? '').toString(),
        categoryId: (j['category_id'] ?? '').toString(),
        streamIcon: (j['stream_icon'] ?? j['cover'] ?? '').toString(),
        containerExtension: (j['container_extension'] ?? 'mp4').toString(),
        demoHls: j['demo_hls']?.toString(),
        rating: (j['rating'] ?? '').toString(),
      );
}
