import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import '../services/xtream_service.dart';
import '../services/host_failover_engine.dart';

class PlayerScreen extends StatefulWidget {
  final ClientSession session;
  final XtreamStreamItem item;
  final String kind;

  const PlayerScreen({super.key, required this.session, required this.item, required this.kind});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  VideoPlayerController? _videoCtrl;
  ChewieController? _chewieCtrl;
  bool loading = true;
  String statusText = 'جاري تشغيل البث من الهوست...';

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  Future<void> _initPlayer({bool tryFailover = false}) async {
    setState(() {
      loading = true;
      statusText = tryFailover ? 'انقطع الهوست! جاري التبديل الآلي للهوست الاحتياطي...' : 'جاري الاتصال بالهوست...';
    });

    if (tryFailover) {
      await HostFailoverEngine.resolveWorkingHost(widget.session, refreshFromPanel: true);
    }

    final url = XtreamService.buildStreamUrl(widget.session, widget.item, widget.kind);
    await _videoCtrl?.dispose();
    _chewieCtrl?.dispose();

    try {
      final ctrl = VideoPlayerController.networkUrl(Uri.parse(url));
      await ctrl.initialize();
      _videoCtrl = ctrl;
      _chewieCtrl = ChewieController(
        videoPlayerController: ctrl,
        autoPlay: true,
        isLive: widget.kind == 'live',
        allowFullScreen: true,
      );
      setState(() => loading = false);
    } catch (_) {
      if (!tryFailover) {
        await _initPlayer(tryFailover: true);
      } else {
        setState(() {
          loading = false;
          statusText = 'تعذر تشغيل القناة على جميع الهوستات الاحتياطية';
        });
      }
    }
  }

  @override
  void dispose() {
    _chewieCtrl?.dispose();
    _videoCtrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: AppConfig.navyCard,
        title: Text(widget.item.name, style: const TextStyle(color: AppConfig.goldLight)),
        actions: [
          TextButton.icon(
            onPressed: () => _initPlayer(tryFailover: true),
            icon: const Icon(Icons.sync, color: AppConfig.orangeAccent),
            label: const Text('تبديل هوست احتياطي', style: TextStyle(color: Colors.white)),
          )
        ],
      ),
      body: Center(
        child: loading
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(color: AppConfig.orangeAccent),
                  const SizedBox(height: 14),
                  Text(statusText, style: const TextStyle(color: Colors.white)),
                ],
              )
            : _chewieCtrl != null
                ? Chewie(controller: _chewieCtrl!)
                : Text(statusText, style: const TextStyle(color: Colors.redAccent)),
      ),
    );
  }
}
