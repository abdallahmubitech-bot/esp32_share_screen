import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../../main.dart';
import '../../device_discovery/data/hub_connection_service.dart';
import '../watch_party_controller.dart';

class WatchPartyPage extends StatefulWidget { const WatchPartyPage({super.key}); @override State<WatchPartyPage> createState() => _WatchPartyPageState(); }
class _WatchPartyPageState extends State<WatchPartyPage> {
  late WatchPartyController party = WatchPartyController(getIt<HubConnectionService>(), isHost: true);
  bool isHost = true;
  bool busy = false;
  void _setRole(bool host) { if (host == isHost) return; party.dispose(); setState(() { isHost = host; party = WatchPartyController(getIt<HubConnectionService>(), isHost: host); }); }
  Future<void> _choose() async {
    final file = await FilePicker.platform.pickFiles(type: FileType.video, allowMultiple: false);
    final path = file?.files.single.path;
    if (path == null) return;
    setState(() => busy = true);
    try { await party.openFile(path); if (mounted) setState(() => busy = false); }
    catch (error) { if (mounted) { setState(() => busy = false); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Unable to open video: $error'))); } }
  }
  @override void dispose() { party.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) {
    final player = party.player;
    return Scaffold(appBar: AppBar(title: const Text('Watch party')), body: ListView(padding: const EdgeInsets.all(20), children: [SegmentedButton<bool>(segments: const [ButtonSegment(value: true, label: Text('Host controls')), ButtonSegment(value: false, label: Text('Viewer'))], selected: {isHost}, onSelectionChanged: (selection) => _setRole(selection.first)), const SizedBox(height: 12), FilledButton.icon(onPressed: busy ? null : _choose, icon: const Icon(Icons.video_library), label: Text(busy ? 'Opening…' : 'Choose local video')), const SizedBox(height: 16),
      if (player != null && player.value.isInitialized) ...[
        AspectRatio(aspectRatio: player.value.aspectRatio, child: VideoPlayer(player)),
        VideoProgressIndicator(player, allowScrubbing: true, padding: const EdgeInsets.symmetric(vertical: 14), onScrubStart: (_) {}, onScrubEnd: () { party.seek(player.value.position); }),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [IconButton(onPressed: () => party.seek(player.value.position - const Duration(seconds: 10)), icon: const Icon(Icons.replay_10)), IconButton(onPressed: () => player.value.isPlaying ? party.pause() : party.play(), icon: Icon(player.value.isPlaying ? Icons.pause_circle : Icons.play_circle), iconSize: 48), IconButton(onPressed: () => party.seek(player.value.position + const Duration(seconds: 10)), icon: const Icon(Icons.forward_10))]),
        const Text('Playback controls synchronize to connected app peers; both devices need access to the same video file.')
      ] else const Text('Select a local video to begin. Video files are not sent through the ESP32; each participant opens their own local copy.')
    ]));
  }
}
