import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ghiotta_app/blocs/session.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/repos/api.dart';
import 'package:ghiotta_app/repos/app_visibility.dart';
import 'package:ghiotta_app/repos/devices.dart';
import 'package:ghiotta_app/repos/discovery.dart';
import 'package:ghiotta_app/repos/local_network.dart';
import 'package:ghiotta_app/repos/server_store.dart';
import 'package:ghiotta_app/repos/token_store.dart';
import 'package:ghiotta_app/router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talker_flutter/talker_flutter.dart';

class GhiottaApp extends StatelessWidget {
  final _router = AppRouter();

  final Talker talker;
  final PackageInfo packageInfo;
  final SharedPreferencesWithCache sharedPreferences;

  GhiottaApp({
    super.key,
    required this.talker,
    required this.packageInfo,
    required this.sharedPreferences,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<Talker>.value(value: talker),
        Provider<PackageInfo>.value(value: packageInfo),
        Provider<ServerStore>(
          create: (_) => ServerStore(sharedPreferences: sharedPreferences),
        ),
        Provider<ApiRepo>(
          create: (context) {
            return ApiRepo(
              talker: talker,
              tokenStore: TokenStore(),
              server: context.read<ServerStore>().remembered,
              dio: Dio(
                BaseOptions(
                  connectTimeout: const Duration(seconds: 10),
                  // Longer than the server waits for a device.
                  receiveTimeout: const Duration(seconds: 30),
                  // The API has no redirects: one could only lead the token
                  // elsewhere.
                  followRedirects: false,
                ),
              ),
            );
          },
          dispose: (_, value) => value.dispose(),
        ),
        Provider<AppVisibility>(
          create: (_) => AppVisibility(),
          dispose: (_, value) => value.dispose(),
        ),
        Provider<DevicesRepo>(
          create: (context) => DevicesRepo(
            talker: talker,
            apiRepo: context.read(),
            appVisibility: context.read(),
          ),
          dispose: (_, value) => value.dispose(),
        ),
        Provider<LocalNetworkRepo>(
          create: (_) => LocalNetworkRepo(talker: talker),
          dispose: (_, value) => value.dispose(),
        ),
        Provider<DiscoveryRepo>(
          create: (context) => DiscoveryRepo(
            talker: talker,
            localNetworkRepo: context.read(),
            appVisibility: context.read(),
          ),
          dispose: (_, value) => value.dispose(),
        ),
        // Not lazy, so that discovery and the session start with the app.
        BlocProvider<SessionBloc>(
          lazy: false,
          create: (context) => SessionBloc(
            apiRepo: context.read(),
            serverStore: context.read(),
            discoveryRepo: context.read(),
            localNetworkRepo: context.read(),
            appVisibility: context.read(),
          ),
        ),
      ],
      child: MaterialApp.router(
        title: 'Ghiotta',
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.green,
            brightness: .light,
          ),
        ),
        darkTheme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.green,
            brightness: .dark,
          ),
        ),
        locale: TranslationProvider.of(context).flutterLocale,
        supportedLocales: AppLocaleUtils.supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        themeMode: .system,
        routerConfig: _router.config(
          navigatorObservers: () => [TalkerRouteObserver(talker)],
        ),
      ),
    );
  }
}
