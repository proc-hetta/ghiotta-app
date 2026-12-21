import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiotta_app/blocs/session.dart';
import 'package:ghiotta_app/pages/connecting.dart';
import 'package:ghiotta_app/pages/dashboard/authorized_devices.dart';
import 'package:ghiotta_app/pages/dashboard/presets.dart';
import 'package:ghiotta_app/pages/dashboard/smart_devices.dart';
import 'package:ghiotta_app/pages/unauthorized.dart';
import 'package:ghiotta_app/repos/api.dart';
import 'package:ghiotta_app/repos/local_network.dart';
import 'package:ghiotta_app/repos/server_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

import '../helpers.dart';

class _FakeApiRepo extends Fake implements ApiRepo {
  @override
  String? authToken = '7f0c1f0e-6a55-4c39-9d0f-0d6f1f5a2b11';
}

void main() {
  Future<MockSessionBloc> openApp(
    WidgetTester tester, {
    LocalNetworkRepo? localNetworkRepo,
    ApiRepo? apiRepo,
  }) async {
    final session = MockSessionBloc(const SessionState.searching());
    await pumpApp(
      tester,
      session: session,
      apiRepo: apiRepo ?? _FakeApiRepo(),
      localNetworkRepo: localNetworkRepo,
    );
    return session;
  }

  testWidgets('shows the page of the session state', (tester) async {
    final session = await openApp(tester);
    Future<void> show(SessionState state) async {
      session.emit(state);
      await settle(tester);
    }

    await show(const SessionState.searching());
    expect(find.text('Searching for a server'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await show(SessionState.unauthorized(testServer));
    expect(find.text('Show this QR code to an admin'), findsOneWidget);
    expect(find.byType(PrettyQrView), findsOneWidget);
    expect(find.byType(ConnectingPage), findsNothing);

    await show(const SessionState.networkDenied());
    expect(find.text('Local network access needed'), findsOneWidget);
    await tester.tap(find.text('Allow'));
    verify(() => session.add(const SessionEvent.networkAccessRequested()))
        .called(1);

    await show(SessionState.failed(testServer, 'unreachable'));
    expect(find.byType(ConnectingPage), findsOneWidget);
    expect(find.byType(UnauthorizedPage), findsNothing);

    await show(authenticated(admin: false));
    expect(find.byType(PresetsPage), findsOneWidget);
    expect(find.byType(ConnectingPage), findsNothing);
    expect(find.byType(UnauthorizedPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows the token of the current server', (tester) async {
    final repo = _FakeApiRepo();
    final session = await openApp(tester, apiRepo: repo);
    session.emit(SessionState.unauthorized(testServer));
    await settle(tester);
    PrettyQrView code() => tester.widget(find.byType(PrettyQrView));
    final before = code();

    // Too fast for the connecting page to be drawn.
    final Server other = (id: '2', url: Uri.parse('http://10.0.0.3:8080'));
    repo.authToken = 'c2b7a0de-15b4-4d7a-8a57-3f1f6f0f9a22';
    session
      ..emit(SessionState.connecting(other))
      ..emit(SessionState.unauthorized(other));
    await settle(tester);
    expect(code(), isNot(same(before)));
  });

  testWidgets('hides the authorized devices from non-admins', (tester) async {
    final session = await openApp(tester);
    session.emit(authenticated(admin: false));
    await settle(tester);
    expect(find.byType(NavigationDestination), findsNWidgets(2));
    expect(find.text('Users'), findsNothing);
  });

  testWidgets('switches tabs, until the session ends', (tester) async {
    final session = await openApp(tester);
    session.emit(authenticated(admin: true));
    await settle(tester);
    expect(find.byType(NavigationDestination), findsNWidgets(3));

    await tester.tap(find.text('Devices'));
    await settle(tester);
    expect(find.byType(SmartDevicesPage), findsOneWidget);

    await tester.tap(find.text('Users'));
    await settle(tester);
    expect(find.byType(AuthorizedDevicesPage), findsOneWidget);

    session.emit(SessionState.unauthorized(testServer));
    await settle(tester);
    expect(find.byType(UnauthorizedPage), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('drops the admin tab even if the check is instant', (
    tester,
  ) async {
    final session = await openApp(tester);
    session.emit(authenticated(admin: true));
    await settle(tester);
    await tester.tap(find.text('Users'));
    await settle(tester);

    // No frame is drawn while connecting.
    session
      ..emit(SessionState.connecting(testServer))
      ..emit(authenticated(admin: false));
    await settle(tester);
    expect(find.byType(NavigationDestination), findsNWidgets(2));
    expect(find.byType(AuthorizedDevicesPage), findsNothing);
    expect(find.byType(PresetsPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('gives a hint after a long search on ${platform.name}', (
      tester,
    ) async {
      final network = FakeLocalNetworkRepo();
      debugDefaultTargetPlatformOverride = platform;
      await openApp(tester, localNetworkRepo: network);
      final hint = find.textContaining('the same network');
      final settings = find.text('Open the settings');
      expect(hint, findsNothing);
      expect(settings, findsNothing);
      await tester.pump(const Duration(seconds: 10));
      expect(hint, findsOneWidget);
      if (platform == TargetPlatform.iOS) {
        await tester.tap(settings);
        expect(network.settings, 1);
      } else {
        expect(settings, findsNothing);
      }
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
