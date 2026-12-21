import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiotta_app/blocs/add_authorized_device.dart';
import 'package:ghiotta_app/blocs/session.dart';
import 'package:ghiotta_app/pages/add_authorized_device.dart';
import 'package:ghiotta_app/pages/dashboard/authorized_devices.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_zxing/scanner.dart';

import '../helpers.dart';

const _token = 'c2b7a0de-15b4-4d7a-8a57-3f1f6f0f9a22';
const _takenToken = '7f0c1f0e-6a55-4c39-9d0f-0d6f1f5a2b11';

/// Follows the rules of ghiotta-server.
class _FakeServer implements HttpClientAdapter {
  List<Map<String, dynamic>> devices = [
    {'id': 2, 'name': 'Kitchen panel', 'admin': false, 'enabled': true},
    {'id': 1, 'name': 'My phone', 'admin': true, 'enabled': true},
  ];
  final requests = <String>[];
  final tokens = <String>[];
  bool isDown = false;

  ResponseBody _json(int status, Object? body) => ResponseBody.fromString(
    body == null ? '' : jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options.method);
    if (isDown) return _json(500, {'status': 500, 'title': 'Down'});
    final id = int.tryParse(options.uri.pathSegments.last);
    final before = [
      for (final device in devices) {...device},
    ];
    ResponseBody response;
    switch (options.method) {
      case 'PATCH':
        final patch = options.data as Map<String, dynamic>;
        if (devices.any((d) => d['id'] != id && d['name'] == patch['name'])) {
          return _json(409, {'status': 409, 'title': 'Conflict'});
        }
        final device = devices.singleWhere((d) => d['id'] == id)..addAll(patch);
        response = _json(200, device);
      case 'POST':
        final data = options.data as Map<String, dynamic>;
        if (data['token'] == _takenToken ||
            devices.any((d) => d['name'] == data['name'])) {
          return _json(409, {'status': 409, 'title': 'Conflict'});
        }
        final device = {
          'id': 3,
          'name': data['name'],
          'admin': data['admin'],
          'enabled': true,
        };
        devices.add(device);
        tokens.add(data['token'] as String);
        response = _json(201, device);
      case 'DELETE':
        devices.removeWhere((d) => d['id'] == id);
        response = _json(204, null);
      default:
        return _json(200, devices);
    }
    if (!devices.any((d) => d['admin'] == true && d['enabled'] == true)) {
      devices = before;
      return _json(422, {'status': 422, 'title': 'Unprocessable'});
    }
    return response;
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _FakeServer server;
  late MockSessionBloc session;

  Future<void> openPage(WidgetTester tester) async {
    session = MockSessionBloc(authenticated(admin: true));
    await pumpApp(tester, session: session, apiRepo: fakeApiRepo(server));
    await tap(tester, find.text('Users'));
  }

  setUp(() => server = _FakeServer());

  // There is no camera in tests: the scanner shows an error.
  Future<void> scan(WidgetTester tester, String code) async {
    final scanner = tester.element(find.byType(BarcodeScanner));
    scanner.read<AddAuthorizedDeviceBloc>().add(
      AddAuthorizedDeviceEvent.codeScanned(code),
    );
    await settle(tester);
  }

  Finder switchOf(String title) => find.widgetWithText(SwitchListTile, title);

  testWidgets('lists the users in a stable order', (tester) async {
    await openPage(tester);
    expect(
      tester.getTopLeft(find.text('My phone')).dy,
      lessThan(tester.getTopLeft(find.text('Kitchen panel')).dy),
    );
    expect(find.text('This device'), findsOneWidget);
    expect(find.widgetWithText(Chip, 'Admin'), findsOneWidget);
  });

  testWidgets('disables and enables a user', (tester) async {
    await openPage(tester);
    await tap(tester, find.text('Kitchen panel'));
    await tap(tester, switchOf('Enabled'));
    expect(server.devices.first['enabled'], isFalse);
    expect(tester.widget<SwitchListTile>(switchOf('Enabled')).value, isFalse);
    expect(find.text('Disabled'), findsOneWidget);

    await tap(tester, switchOf('Enabled'));
    expect(server.devices.first['enabled'], isTrue);
  });

  testWidgets('deletes a user only once confirmed', (tester) async {
    await openPage(tester);
    await tap(tester, find.text('Kitchen panel'));
    await tap(tester, find.widgetWithText(ListTile, 'Delete'));
    await tap(tester, find.text('Cancel'));
    expect(server.devices, hasLength(2));

    await tap(tester, find.widgetWithText(ListTile, 'Delete'));
    await tap(tester, find.widgetWithText(TextButton, 'Delete'));
    expect(server.devices, hasLength(1));
    expect(find.text('Kitchen panel'), findsNothing);
    // The sheet is closed too, but not the page.
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(AuthorizedDevicesPage), findsOneWidget);
  });

  testWidgets('renames a user, unless the name is taken', (tester) async {
    await openPage(tester);
    await tap(tester, find.text('Kitchen panel'));
    await tap(tester, find.byTooltip('Rename'));
    await tester.enterText(find.byType(TextField), 'Hall');
    await settle(tester);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Save'))
          .onPressed,
      isNull,
    );

    await tester.enterText(find.byType(TextField), 'My phone');
    await settle(tester);
    await tap(tester, find.text('Save'));
    expect(find.text('This name is already in use'), findsOneWidget);

    await tap(tester, find.byTooltip('Rename'));
    await tester.enterText(find.byType(TextField), 'Hall panel');
    await settle(tester);
    await tap(tester, find.text('Save'));
    expect(find.text('This name is already in use'), findsNothing);
    expect(find.text('Hall panel'), findsNWidgets(2));
  });

  testWidgets('warns before demoting this device, and shows the refusal', (
    tester,
  ) async {
    await openPage(tester);
    await tap(tester, find.text('My phone'));
    await tap(tester, switchOf('Admin'));
    expect(find.text('This is your device'), findsOneWidget);
    expect(server.requests, isNot(contains('PATCH')));

    await tap(tester, find.text('Continue'));
    expect(find.text('At least one enabled admin must remain'), findsOneWidget);
    expect(tester.widget<SwitchListTile>(switchOf('Admin')).value, isTrue);

    // Dismissed with the sheet.
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
    await tap(tester, find.text('Kitchen panel'));
    expect(find.text('At least one enabled admin must remain'), findsNothing);
  });

  testWidgets('closes the sheet and dialogs when no longer an admin', (
    tester,
  ) async {
    await openPage(tester);
    await tap(tester, find.text('Kitchen panel'));
    await tap(tester, find.byTooltip('Rename'));
    // The check may be too fast for the connecting page to be drawn.
    session
      ..emit(SessionState.connecting(testServer))
      ..emit(authenticated(admin: false));
    await settle(tester);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(AuthorizedDevicesPage), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('closes everything when the session ends', (tester) async {
    await openPage(tester);
    await tap(tester, find.text('Kitchen panel'));
    await tap(tester, find.widgetWithText(ListTile, 'Delete'));
    session.emit(SessionState.connecting(testServer));
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('can retry when the first load fails', (tester) async {
    server.isDown = true;
    await openPage(tester);
    expect(find.text("Couldn't load the users"), findsOneWidget);
    server.isDown = false;
    await tap(tester, find.text('Retry'));
    expect(find.text('My phone'), findsOneWidget);
  });

  testWidgets('loads again on pull and when the tab is reopened', (
    tester,
  ) async {
    await openPage(tester);
    expect(server.requests, ['GET']);

    await tester.fling(find.text('My phone'), const Offset(0, 300), 1000);
    await settle(tester);
    expect(server.requests, ['GET', 'GET']);

    await tap(tester, find.text('Presets').last);
    expect(server.requests, hasLength(2));
    server.devices.removeAt(0);
    await tap(tester, find.text('Users').last);
    expect(server.requests, hasLength(3));
    expect(find.text('Kitchen panel'), findsNothing);
  });

  testWidgets('adds the device whose code is scanned', (tester) async {
    await openPage(tester);
    await tap(tester, find.byType(FloatingActionButton));
    expect(find.byType(AddAuthorizedDevicePage), findsOneWidget);
    // Above the tabs.
    expect(find.byType(NavigationBar), findsNothing);

    await scan(tester, 'https://example.com');
    expect(find.text("This isn't the QR code of a device"), findsOneWidget);

    await scan(tester, _token);
    expect(find.byType(BarcodeScanner), findsNothing);
    final add = find.widgetWithText(FilledButton, 'Add a user');
    expect(tester.widget<FilledButton>(add).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'Hall tablet');
    await settle(tester);
    await tap(tester, add);
    expect(server.tokens, [_token]);
    expect(server.devices.last['admin'], isFalse);
    expect(find.byType(AddAuthorizedDevicePage), findsNothing);
    expect(find.text('Hall tablet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps the form when the device is already registered', (
    tester,
  ) async {
    await openPage(tester);
    await tap(tester, find.byType(FloatingActionButton));
    await scan(tester, _takenToken);
    await tester.enterText(find.byType(TextField), 'Hall tablet');
    await settle(tester);
    await tap(tester, find.widgetWithText(FilledButton, 'Add a user'));
    expect(
      find.text('This name or this device is already registered'),
      findsOneWidget,
    );
    expect(find.text('Hall tablet'), findsOneWidget);

    await tap(tester, find.text('Scan again'));
    expect(find.byType(BarcodeScanner), findsOneWidget);
  });

  testWidgets('closes the add page when no longer an admin', (tester) async {
    await openPage(tester);
    await tap(tester, find.byType(FloatingActionButton));
    session
      ..emit(SessionState.connecting(testServer))
      ..emit(authenticated(admin: false));
    await settle(tester);
    expect(find.byType(AddAuthorizedDevicePage), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('a scanned token is not in the events, which are logged', () {
    const event = AddAuthorizedDeviceEvent.codeScanned(_token);
    expect(event.toString(), isNot(contains(_token)));
  });
}
