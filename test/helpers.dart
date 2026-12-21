import 'dart:async';
import 'dart:convert';

import 'package:bloc_test/bloc_test.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiotta_app/blocs/session.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/repos/api.dart';
import 'package:ghiotta_app/repos/app_visibility.dart';
import 'package:ghiotta_app/repos/devices.dart';
import 'package:ghiotta_app/repos/local_network.dart';
import 'package:ghiotta_app/repos/server_store.dart';
import 'package:ghiotta_app/repos/token_store.dart';
import 'package:ghiotta_app/router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rxdart/rxdart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talker/talker.dart';

final Server testServer = (id: '1', url: Uri.parse('http://10.0.0.2:8080'));

Talker silentTalker() =>
    Talker(settings: TalkerSettings(useConsoleLogs: false));

class FakePreferences extends Fake implements SharedPreferencesWithCache {
  final values = <String, String>{};

  /// With [server] as the one that last accepted this device.
  FakePreferences([Server? server]) {
    if (server == null) return;
    values[ServerStore.preference] = jsonEncode({
      'remembered': {'id': server.id, 'url': server.url.toString()},
      'secureHosts': {
        if (server.url.isScheme('https')) server.id: server.url.host,
      },
    });
  }

  @override
  String? getString(String key) => values[key];

  @override
  Future<void> setString(String key, String value) async => values[key] = value;
}

ApiRepo fakeApiRepo(
  HttpClientAdapter adapter, {
  ServerStore? serverStore,
  Talker? talker,
}) => ApiRepo(
  talker: talker ?? silentTalker(),
  dio: Dio()..httpClientAdapter = adapter,
  tokenStore: TokenStore(),
  server: serverStore == null ? testServer : serverStore.remembered,
);

class EmptyDevicesRepo extends Fake implements DevicesRepo {
  @override
  final ValueStream<DeviceFeed> feed = BehaviorSubject.seeded(
    const DeviceFeed(),
  );
}

class FakeLocalNetworkRepo extends Fake implements LocalNetworkRepo {
  final subject = BehaviorSubject<bool?>.seeded(true);
  int requests = 0;
  int settings = 0;

  @override
  ValueStream<bool?> get accessStream => subject.stream;

  @override
  Future<void> request() async => requests++;

  @override
  Future<void> openSettings() async => settings++;
}

class MockSessionBloc extends MockBloc<SessionEvent, SessionState>
    implements SessionBloc {
  final _states = StreamController<SessionState>();

  MockSessionBloc(SessionState initialState) {
    whenListen(this, _states.stream, initialState: initialState);
  }

  @override
  void emit(SessionState state) => _states.add(state);
}

SessionState authenticated({required bool admin}) => SessionState.authenticated(
  testServer,
  AuthorizedDevice(id: 1, name: 'My phone', admin: admin, enabled: true),
);

AppVisibility createVisibility() {
  final visibility = AppVisibility();
  addTearDown(visibility.dispose);
  return visibility;
}

void _go(List<AppLifecycleState> states) => states.forEach(
  TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged,
);

void hideApp() => _go([.inactive, .hidden, .paused]);

void showApp() => _go([.hidden, .inactive, .resumed]);

Future<void> pumpApp(
  WidgetTester tester, {
  required SessionBloc session,
  required ApiRepo apiRepo,
  DevicesRepo? devicesRepo,
  LocalNetworkRepo? localNetworkRepo,
}) async {
  LocaleSettings.setLocaleSync(AppLocale.en);
  await tester.pumpWidget(
    TranslationProvider(
      child: MultiRepositoryProvider(
        providers: [
          RepositoryProvider<ApiRepo>.value(value: apiRepo),
          RepositoryProvider<DevicesRepo>.value(
            value: devicesRepo ?? EmptyDevicesRepo(),
          ),
          RepositoryProvider<LocalNetworkRepo>.value(
            value: localNetworkRepo ?? FakeLocalNetworkRepo(),
          ),
        ],
        child: BlocProvider<SessionBloc>.value(
          value: session,
          child: MaterialApp.router(routerConfig: AppRouter().config()),
        ),
      ),
    ),
  );
  await settle(tester);
}

/// Pumps past the transitions: progress indicators never settle.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder);
  await settle(tester);
}
