enum PlaybackAction { play, pause, seek, hostChanged }
class PlaybackEvent {
  const PlaybackEvent({required this.action, required this.positionMs, required this.atEpochMs, this.mediaId});
  final PlaybackAction action;
  final int positionMs;
  final int atEpochMs;
  final String? mediaId;
  Map<String, Object?> toJson() => {'type': action.name.toUpperCase(), 'positionMs': positionMs, 'atEpochMs': atEpochMs, if (mediaId != null) 'mediaId': mediaId};
  static PlaybackEvent fromJson(Map<String, dynamic> json) => PlaybackEvent(
    action: PlaybackAction.values.firstWhere((e) => e.name.toUpperCase() == json['type']),
    positionMs: json['positionMs'] as int? ?? 0, atEpochMs: json['atEpochMs'] as int? ?? 0, mediaId: json['mediaId'] as String?);
}
