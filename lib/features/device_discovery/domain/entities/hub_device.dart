class HubDevice {
  const HubDevice({required this.name, required this.host, this.floor, this.mode = 'unknown'});
  final String name;
  final String host;
  final String? floor;
  final String mode;
}
