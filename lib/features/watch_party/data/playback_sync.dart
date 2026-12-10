import 'package:video_player/video_player.dart';
import '../../../core/network/websocket_manager.dart';
import '../domain/playback_event.dart';

/// Uses epoch timestamps so receivers can compensate for message transit delay.
class PlaybackSync {
  PlaybackSync(this._socket);
  final WebSocketManager _socket;
  void publish(PlaybackAction action, Duration position, {String? mediaId}) => _socket.send(PlaybackEvent(
    action: action, positionMs: position.inMilliseconds, atEpochMs: DateTime.now().millisecondsSinceEpoch, mediaId: mediaId).toJson());
  Future<void> apply(VideoPlayerController player, PlaybackEvent event) async {
    final elapsed = (DateTime.now().millisecondsSinceEpoch - event.atEpochMs).clamp(0, 2000).toInt();
    final target = Duration(milliseconds: event.positionMs + (event.action == PlaybackAction.play ? elapsed : 0));
    if ((player.value.position - target).inMilliseconds.abs() > 450) await player.seekTo(target);
    switch (event.action) { case PlaybackAction.play: await player.play(); case PlaybackAction.pause: await player.pause(); case PlaybackAction.seek: await player.seekTo(target); case PlaybackAction.hostChanged: break; }
  }
}
