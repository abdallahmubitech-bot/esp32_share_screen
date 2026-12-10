import 'dart:async';
import 'dart:io';
import 'package:video_player/video_player.dart';
import '../../device_discovery/data/hub_connection_service.dart';
import '../domain/playback_event.dart';

/// Coordinates a local video player with hub events. Only the host publishes
/// controls; pass isHost=false on viewers to avoid echo loops.
class WatchPartyController {
  WatchPartyController(this._hub, {required this.isHost});
  final HubConnectionService _hub;
  final bool isHost;
  VideoPlayerController? player;
  StreamSubscription<Map<String, dynamic>>? _events;
  bool _applyingRemote = false;

  Future<void> openFile(String path) async {
    await player?.dispose();
    final controller = VideoPlayerController.file(File(path));
    player = controller;
    await controller.initialize();
    controller.addListener(_onPlayerChanged);
    _events ??= _hub.events.listen(_onRemoteEvent);
  }
  Future<void> play() async { await player?.play(); _publish(PlaybackAction.play); }
  Future<void> pause() async { await player?.pause(); _publish(PlaybackAction.pause); }
  Future<void> seek(Duration position) async { await player?.seekTo(position); _publish(PlaybackAction.seek); }
  void _onPlayerChanged() { /* UI may listen to player; publishing is done by explicit controls. */ }
  void _publish(PlaybackAction action) {
    final current = player;
    if (!isHost || _applyingRemote || current == null || !current.value.isInitialized) return;
    _hub.send({'type': action.name.toUpperCase(), 'positionMs': current.value.position.inMilliseconds,
      'atEpochMs': DateTime.now().millisecondsSinceEpoch, 'mediaId': current.dataSource});
  }
  Future<void> _onRemoteEvent(Map<String, dynamic> event) async {
    if (isHost) return;
    final type = event['type'];
    PlaybackAction? action;
    for (final value in PlaybackAction.values) { if (value.name.toUpperCase() == type) { action = value; break; } }
    final controller = player;
    if (action == null || controller == null || !controller.value.isInitialized) return;
    _applyingRemote = true;
    try {
      final pos = (event['positionMs'] as num?)?.toInt() ?? 0;
      final elapsed = action == PlaybackAction.play ? (DateTime.now().millisecondsSinceEpoch - ((event['atEpochMs'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch)).clamp(0, 2000).toInt() : 0;
      final target = Duration(milliseconds: pos + elapsed);
      if ((controller.value.position - target).inMilliseconds.abs() > 400) await controller.seekTo(target);
      if (action == PlaybackAction.play) await controller.play();
      if (action == PlaybackAction.pause) await controller.pause();
      if (action == PlaybackAction.seek) await controller.seekTo(target);
    } finally { _applyingRemote = false; }
  }
  Future<void> dispose() async { await _events?.cancel(); await player?.dispose(); }
}
