import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:bonsoir/bonsoir.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/api_client.dart';
import '../../data/hub_connection_service.dart';
import '../../data/bonjour_discovery_service.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../main.dart';
import '../../../guest_portal/data/guest_server.dart';
import '../../domain/repositories/hub_repository.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});
  @override ConsumerState<HomePage> createState() => _HomePageState();
}
class _HomePageState extends ConsumerState<HomePage> {
  HubStatus status = HubStatus.disconnected;
  String mode = 'Router / Office';
  final addressController = TextEditingController(text: 'http://smartcast.local:8080');
  final discovery = BonjourDiscoveryService();
  StreamSubscription<BonsoirService>? discoverySubscription;
  String discoveryLabel = 'mDNS idle';
  StreamSubscription<Map<String, dynamic>>? eventSubscription;
  String currentFloor = 'Floor-1';
  @override void initState() { super.initState(); eventSubscription = getIt<HubConnectionService>().events.listen((event) {
    if (event['type'] == 'ROOM_CHANGED' && mounted) setState(() => currentFloor = event['floor'] as String? ?? currentFloor);
  }); }
  @override void dispose() { addressController.dispose(); eventSubscription?.cancel(); discoverySubscription?.cancel(); discovery.dispose(); super.dispose(); }
  Future<void> _scanMdns() async {
    setState(() => discoveryLabel = 'Searching…');
    await discoverySubscription?.cancel();
    discoverySubscription = discovery.services.listen((service) {
      final host = service.host;
      if (host != null && mounted) setState(() { addressController.text = 'http://$host:${service.port}'; discoveryLabel = 'Found ${service.name}'; });
    });
    try { await discovery.start(); } catch (_) { if (mounted) setState(() => discoveryLabel = 'mDNS unavailable; enter IP manually'); }
  }
  Future<void> _connect() async {
    setState(() => status = HubStatus.connecting);
    try {
      getIt<ApiClient>().setHubAddress(addressController.text);
      try { await getIt<ApiClient>().dio.post<void>('/api/wifi/configure', data: {'mode': mode == 'Home Offline' ? 'AP' : 'STA'}); } catch (_) { /* Real firmware requires SSID/password provisioning; simulator accepts mode-only requests. */ }
      await getIt<HubRepository>().discover();
      await getIt<HubConnectionService>().connect();
      if (mounted) setState(() => status = HubStatus.connected);
    } catch (_) { if (mounted) setState(() => status = HubStatus.error); }
  }
  Future<void> _simulateFloor(String floor) async {
    setState(() => currentFloor = floor);
    if (getIt<HubConnectionService>().isConnected) getIt<HubConnectionService>().send({'type':'ROOM_CHANGED','floor':floor,'source':'debug-simulator'});
  }
  Future<void> _guestSheet() async {
    String guestUrl;
    try { guestUrl = (await getIt<GuestServer>().start()).toString(); }
    catch (error) { if (mounted) _message(context, 'Could not start guest server: $error'); return; }
    if (!mounted) return;
    await showModalBottomSheet<void>(context: context, isScrollControlled: true,
    backgroundColor: const Color(0xFF151C2E), builder: (context) => Padding(padding: const EdgeInsets.all(28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('Guest viewing', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        const SizedBox(height: 14), const Text('Guests on the same Wi-Fi can scan this code. Start a guest session to activate the local receiver.'),
        const SizedBox(height: 18), QrImageView(data: guestUrl, size: 190, backgroundColor: Colors.white),
        SelectableText(guestUrl), const SizedBox(height: 20)])));
  }
  @override Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
    final width = box.maxWidth;
    return Scaffold(body: SafeArea(child: SingleChildScrollView(padding: EdgeInsets.symmetric(horizontal: Responsive.pagePadding(width), vertical: 28),
      child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1280), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Container(width: 46, height: 46, decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, borderRadius: BorderRadius.circular(15)), child: const Icon(Icons.cast_connected, color: Colors.black)),
          const SizedBox(width: 14), const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('SMARTCAST', style: TextStyle(fontSize: 12, letterSpacing: 2, color: Colors.white60)), Text('Your screen, everywhere', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold))])),
          _StatusBadge(status: status)]), const SizedBox(height: 42),
        Text('Good evening', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)), const SizedBox(height: 8),
        const Text('Connect your rooms and make every screen part of the moment.', style: TextStyle(color: Colors.white60, fontSize: 16)), const SizedBox(height: 28),
        GridView.count(crossAxisCount: Responsive.columns(width), shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 16, mainAxisSpacing: 16, childAspectRatio: width < 600 ? 1.4 : 1.65,
          children: [_ModeCard(icon: Icons.router_outlined, title: 'Office / Router', subtitle: 'Use your existing Wi-Fi for range and internet.', selected: mode == 'Router / Office', onTap: () => setState(() => mode = 'Router / Office')),
            _ModeCard(icon: Icons.wifi_tethering, title: 'Home Offline', subtitle: 'Connect directly to SmartCast-Hub. No internet needed.', selected: mode == 'Home Offline', onTap: () => setState(() => mode = 'Home Offline'))]),
        const SizedBox(height: 18), Row(children: [Expanded(child: TextField(controller: addressController, decoration: const InputDecoration(labelText: 'Hub address (mDNS or laptop IP)', hintText: 'http://192.168.1.10:8080'))), const SizedBox(width: 10), OutlinedButton(onPressed: _scanMdns, child: const Text('Find hub')), const SizedBox(width: 8), OutlinedButton(onPressed: _connect, child: const Text('Connect'))]),
        Text(discoveryLabel, style: const TextStyle(color: Colors.white54, fontSize: 12)), 
        if (kDebugMode) ...[const SizedBox(height: 12), Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [const Text('Debug room beacon:', style: TextStyle(color: Colors.white60)), ChoiceChip(label: const Text('Floor 1'), selected: currentFloor == 'Floor-1', onSelected: (_) => _simulateFloor('Floor-1')), ChoiceChip(label: const Text('Floor 2'), selected: currentFloor == 'Floor-2', onSelected: (_) => _simulateFloor('Floor-2')), Text('Current: $currentFloor', style: const TextStyle(color: Colors.white54))])],
        const SizedBox(height: 24), Card(child: Padding(padding: const EdgeInsets.all(24), child: Row(children: [Icon(Icons.hub_outlined, size: 34, color: Theme.of(context).colorScheme.secondary), const SizedBox(width: 18), const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('ESP32 Smart Hub', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), SizedBox(height: 5), Text('Room discovery · TV remote · Playback sync', style: TextStyle(color: Colors.white60))])), FilledButton.icon(onPressed: _connect, icon: Icon(status == HubStatus.connected ? Icons.check : Icons.link), label: Text(status == HubStatus.connecting ? 'Connecting' : status == HubStatus.connected ? 'Connected' : 'Connect'))]))),
        const SizedBox(height: 26), Text('Start sharing', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)), const SizedBox(height: 14),
        Wrap(spacing: 14, runSpacing: 14, children: [ActionCard(icon: Icons.screen_share_outlined, title: 'Cast a screen', onTap: () => context.push('/cast')), ActionCard(icon: Icons.movie_outlined, title: 'Watch together', onTap: () => context.push('/watch')), ActionCard(icon: Icons.qr_code_2, title: 'Invite a guest', onTap: () => context.push('/cast'))]),
        const SizedBox(height: 28), const Text('Direct media path: WebRTC peer-to-peer · Hub handles control only', style: TextStyle(color: Colors.white38))]))))));
  });
  void _message(BuildContext context, String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
class _StatusBadge extends StatelessWidget { const _StatusBadge({required this.status}); final HubStatus status;
 @override Widget build(BuildContext context) { final connected = status == HubStatus.connected; return Chip(avatar: Icon(connected ? Icons.circle : Icons.circle_outlined, size: 12, color: connected ? Colors.greenAccent : Colors.amber), label: Text(connected ? 'Hub online' : status == HubStatus.error ? 'Hub offline' : 'Hub not connected')); } }
class _ModeCard extends StatelessWidget { const _ModeCard({required this.icon, required this.title, required this.subtitle, required this.selected, required this.onTap}); final IconData icon; final String title, subtitle; final bool selected; final VoidCallback onTap;
 @override Widget build(BuildContext context) => Card(color: selected ? const Color(0xFF282849) : null, child: InkWell(borderRadius: BorderRadius.circular(24), onTap: onTap, child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: Theme.of(context).colorScheme.primary, size: 28), const Spacer(), Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)), const SizedBox(height: 5), Text(subtitle, style: const TextStyle(color: Colors.white60), maxLines: 2)])))); }
class ActionCard extends StatelessWidget { const ActionCard({required this.icon, required this.title, required this.onTap}); final IconData icon; final String title; final VoidCallback onTap;
 @override Widget build(BuildContext context) => SizedBox(width: 210, child: Card(child: InkWell(borderRadius: BorderRadius.circular(24), onTap: onTap, child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: Theme.of(context).colorScheme.secondary, size: 28), const SizedBox(height: 20), Text(title, style: const TextStyle(fontWeight: FontWeight.w600))]))))); }
