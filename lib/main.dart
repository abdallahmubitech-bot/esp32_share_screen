import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'core/network/api_client.dart';
import 'core/theme/app_theme.dart';
import 'features/device_discovery/data/datasources/hub_remote_data_source.dart';
import 'features/device_discovery/data/repositories/hub_repository_impl.dart';
import 'core/network/websocket_manager.dart';
import 'features/device_discovery/data/hub_connection_service.dart';
import 'features/device_discovery/domain/repositories/hub_repository.dart';
import 'features/device_discovery/presentation/pages/home_page.dart';
import 'features/guest_portal/data/guest_server.dart';
import 'features/screen_cast/presentation/screen_cast_page.dart';
import 'features/watch_party/presentation/watch_party_page.dart';

final getIt = GetIt.instance;
Future<void> configureDependencies() async {
  getIt.registerLazySingleton<ApiClient>(ApiClient.new);
  getIt.registerLazySingleton<HubRemoteDataSource>(() => HubRemoteDataSource(getIt<ApiClient>()));
  getIt.registerLazySingleton<HubRepository>(() => HubRepositoryImpl(getIt<HubRemoteDataSource>()));
  getIt.registerLazySingleton<WebSocketManager>(WebSocketManager.new);
  getIt.registerLazySingleton<HubConnectionService>(() => HubConnectionService(getIt<ApiClient>().dio, getIt<WebSocketManager>()));
  getIt.registerLazySingleton<GuestServer>(GuestServer.new);
}
final router = GoRouter(routes: [GoRoute(path: '/', builder: (context, state) => const HomePage()), GoRoute(path: '/cast', builder: (context, state) => const ScreenCastPage()), GoRoute(path: '/watch', builder: (context, state) => const WatchPartyPage())]);
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDependencies();
  runApp(const ProviderScope(child: SmartCastApp()));
}
class SmartCastApp extends StatelessWidget {
  const SmartCastApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp.router(title: 'SmartCast', theme: AppTheme.dark(),
    darkTheme: AppTheme.dark(), themeMode: ThemeMode.dark, routerConfig: router, debugShowCheckedModeBanner: false);
}
