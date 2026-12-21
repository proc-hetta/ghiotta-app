import 'package:flutter_test/flutter_test.dart';
import 'package:ghiotta_app/blocs/add_smart_device.dart';
import 'package:ghiotta_app/blocs/smart_devices.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/repos/devices.dart';

import '../devices_server.dart';
import '../helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const id = DeviceId(nodeId: 1, endpointId: 1);
  late FakeDevicesServer server;
  late DevicesRepo repo;
  late SmartDevicesBloc bloc;

  Future<void> settle([int ms = 20]) =>
      Future.delayed(Duration(milliseconds: ms));

  void start({double? fade, bool dimmable = false}) {
    server = FakeDevicesServer([
      device(
        '1:1',
        'light',
        name: 'lamp',
        actions: onOff,
        fields: {
          'on': false,
          if (dimmable) 'brightness': 60,
          'fade_seconds': ?fade,
        },
      ),
      device('3:1', 'light'),
      device('2:1', 'relay', name: 'Heater', actions: onOff),
    ]);
    final apiRepo = fakeApiRepo(server);
    repo = DevicesRepo(
      talker: silentTalker(),
      apiRepo: apiRepo,
      appVisibility: createVisibility(),
    );
    bloc = SmartDevicesBloc(
      apiRepo: apiRepo,
      devicesRepo: repo,
      reportTimeout: const Duration(milliseconds: 100),
    );
    addTearDown(() async {
      await bloc.close();
      await repo.dispose();
    });
  }

  Future<void> until(bool Function(SmartDevicesState state) test) async {
    if (!test(bloc.state)) {
      await bloc.stream.firstWhere(test).timeout(const Duration(seconds: 5));
    }
  }

  Future<void> loaded() => until((state) => state.devices != null);

  void move(bool on) => bloc.add(SmartDevicesEvent.switchRequested(id, on));
  List<String> sent() => [
    for (final request in server.requests)
      RegExp('"action":"(.*?)"').firstMatch(request)!.group(1)!,
  ];

  test('sorts by name, unnamed last', () async {
    start();
    await loaded();
    expect(bloc.state.devices!.map((d) => d.name), ['Heater', 'lamp', null]);
  });

  test('switches with plain on and off', () async {
    start();
    await loaded();
    move(true);
    await settle(1);
    expect(bloc.state.switching, {id: true});
    await until((state) => state.switching.isEmpty);
    expect(bloc.state.find(id)!.on, isTrue);
    expect(sent(), ['on']);
  });

  test('never switches a light that is still fading', () async {
    start(fade: 0.2, dimmable: true);
    await loaded();
    move(true);
    await settle();
    move(false);
    await settle(300);
    // Reported on long ago, but fading.
    expect(bloc.state.find(id)!.on, isTrue);
    expect(sent(), ['on']);
    expect(bloc.state.switching, {id: false});
    await settle(250);
    expect(sent(), ['on', 'off']);
    await settle(550);
    expect(bloc.state.switching, isEmpty);
  });

  test('sends only the last position chosen while busy', () async {
    start(fade: 0.1, dimmable: true);
    await loaded();
    move(true);
    await settle();
    move(false);
    move(true);
    await settle(600);
    expect(sent(), ['on']);
    expect(bloc.state.switching, isEmpty);
    expect(bloc.state.find(id)!.on, isTrue);
  });

  test('goes back to the real state when the command fails', () async {
    start();
    await loaded();
    server.intercept = (options) =>
        options.path.contains('actions') ? 504 : null;
    move(true);
    await until((state) => state.failure != null && state.switching.isEmpty);
    expect(bloc.state.find(id)!.on, isFalse);
    final failure = bloc.state.failure;
    expect(failure!.device.name, 'lamp');
    move(true);
    await settle();
    expect(bloc.state.failure, isNot(same(failure)));
  });

  test('gives up on a device that never reports', () async {
    start();
    server.reports = false;
    await loaded();
    move(true);
    await settle(60);
    expect(bloc.state.switching, {id: true});
    await settle(100);
    expect(bloc.state.switching, isEmpty);
  });

  test('can be closed while switching', () async {
    start(fade: 0.2, dimmable: true);
    await loaded();
    move(true);
    await settle();
    await bloc.close();
    await settle(600);
  });

  group('adding', () {
    late AddSmartDeviceBloc add;
    setUp(() async {
      start();
      await loaded();
      add = AddSmartDeviceBloc(
        apiRepo: fakeApiRepo(server),
        retryDelay: const Duration(milliseconds: 5),
      );
      addTearDown(add.close);
    });

    test('makes a new light fade, waiting for it to be listed', () async {
      var refusals = 2;
      server.intercept = (options) =>
          options.path.contains('actions') && refusals-- > 0 ? 404 : null;
      add
        ..add(const AddSmartDeviceEvent.codeScanned('MT:Y.K9042C00KA0648G00'))
        ..add(const AddSmartDeviceEvent.submitted(name: 'Desk'));
      await add.stream.firstWhere((state) => state is AddSmartDeviceAdded);
      expect(
        server.requests.last,
        'POST /devices/9:1/actions {"seconds":0.5,"action":"set_fade"}',
      );
      expect(server.requests, hasLength(4));
    });

    test('is added even when the fade is refused', () async {
      server.intercept = (options) =>
          options.path.contains('actions') ? 502 : null;
      add
        ..add(const AddSmartDeviceEvent.typingRequested())
        ..add(
          const AddSmartDeviceEvent.submitted(
            code: ' 3497-0112-332 ',
            name: 'Desk',
            wifi: WifiCredentials(ssid: 'home', password: 'secret'),
          ),
        );
      await add.stream.firstWhere((state) => state is AddSmartDeviceAdded);
      expect(add.state, isA<AddSmartDeviceAdded>());
      expect(
        server.requests.first,
        'POST /matter/commission {"code":"3497-0112-332","name":"Desk",'
        '"wifi":{"ssid":"home","password":"secret"}}',
      );
    });

    test('never logs codes and passwords', () {
      const secrets = [
        AddSmartDeviceEvent.codeScanned('20202021'),
        AddSmartDeviceEvent.submitted(
          code: '20202021',
          name: 'Desk',
          wifi: WifiCredentials(ssid: 'home', password: 'secret'),
        ),
      ];
      for (final event in secrets) {
        expect('$event', isNot(anyOf(contains('2020'), contains('secret'))));
      }
    });
  });

  test('accepts the codes the server accepts', () {
    for (final code in [
      'MT:Y.K9042C00KA0648G00',
      '3497-0112-332',
      '3497 0112 332',
      '20202021',
      '1' * 21,
      ' 34970112332 ',
    ]) {
      expect(isValidMatterCode(code), isTrue, reason: code);
    }
    for (final code in [
      '',
      'MT:',
      'https://a.b',
      '123',
      '1' * 12,
      'c2b7a0de',
    ]) {
      expect(isValidMatterCode(code), isFalse, reason: code);
    }
  });
}
