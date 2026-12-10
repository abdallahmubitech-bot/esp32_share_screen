class CastSession {
  const CastSession({required this.id, required this.isSharing, this.peerId});
  final String id;
  final bool isSharing;
  final String? peerId;
}
