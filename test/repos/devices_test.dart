import 'package:flutter_test/flutter_test.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/repos/devices.dart';

import '../devices_server.dart';
import '../helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeDevicesServer server;
  late DevicesRepo repo;

  setUp(() {
    server = FakeDevicesServer([
      device('1:1', 'light', name: 'Lamp', fields: {'on': true}),
    ]);
    repo = DevicesRepo(
      talker: silentTalker(),
      apiRepo: fakeApiRepo(server),
      appVisibility: createVisibility(),
      retryDelay: const Duration(milliseconds: 30),
    );
  });
  tearDown(() => repo.dispose());

  Future<void> settle([int ms = 100]) =>
      Future.delayed(Duration(milliseconds: ms));
  List<String?>? names() =>
      repo.feed.value.devices?.map((d) => d.name).toList();

  test('connects only while listened to', () async {
    await settle();
    expect(server.streams, isEmpty);
    final first = repo.feed.listen((_) {});
    final second = repo.feed.listen((_) {});
    await settle(200);
    expect(server.streams, hasLength(1));
    expect(names(), ['Lamp']);

    await first.cancel();
    await settle();
    expect(names(), ['Lamp']);
    await second.cancel();
    await settle();
    expect(names(), isNull);
    expect(server.streams, hasLength(1));

    final third = repo.feed.listen((_) {});
    await settle();
    expect(server.streams, hasLength(2));
    expect(names(), ['Lamp']);
    await third.cancel();
  });

  test('follows every event', () async {
    repo.feed.listen((_) {});
    await settle();
    server.change('1:1', {'on': false, 'name': 'Desk lamp'});
    server.send('device', {'device': device('2:1', 'relay', name: 'Plug')});
    server.send('connection', {'connected': false});
    server.send('preset', {
      'preset': {'id': 1, 'name': 'Evening', 'devices': <Object>[]},
    });
    await settle();
    expect(names(), ['Desk lamp', 'Plug']);
    expect(repo.feed.value.devices!.first.on, isFalse);
    expect(repo.feed.value.isMatterConnected, isFalse);
    expect(repo.feed.value.presets!.single.name, 'Evening');

    server.send('removed', {'id': '1:1'});
    server.send('preset_removed', {'id': 1});
    server.send('connection', {'connected': true});
    await settle();
    expect(names(), ['Plug']);
    expect(repo.feed.value.presets, isEmpty);
    expect(repo.feed.value.isMatterConnected, isTrue);
  });

  test(
    'reads events split anywhere, and skips what it does not know',
    () async {
      repo.feed.listen((_) {});
      await settle();
      server.sendRaw(': keep-alive\n\nevent: dev');
      server.sendRaw('ice\ndata: {"seq":5,"device":{"id":"2:1","name":"Caff');
      server.sendRaw(
        'è","kind":"toaster","online":true,"subtype":"new","fade_seconds":0.5,'
        '"actions":["on","dance","set_fade"]}}\n\n',
      );
      server.sendRaw('event: device\ndata: {"seq":6}\n\n');
      server.sendRaw('event: device\ndata: not json\n\n');
      server.sendRaw('event: party\ndata: {"seq":7}\n\n');
      await settle();
      expect(names(), ['Lamp', 'Caffè']);
      final added = repo.feed.value.devices!.last;
      expect(added.kind, DeviceKind.unknown);
      expect(added.subtype, isNull);
      expect(added.fadeSeconds, 0.5);
      expect(added.actions, [ActionKind.on, ActionKind.setFade]);
      expect(repo.feed.value.isInterrupted, isFalse);
    },
  );

  test('keeps the devices and connects again when interrupted', () async {
    repo.feed.listen((_) {});
    await settle();
    server.intercept = (_) => 500;
    await server.streams.last.close();
    await repo.feed.firstWhere((feed) => feed.isInterrupted);
    expect(names(), ['Lamp']);

    // Several attempts fail.
    await settle();
    expect(repo.feed.value.isInterrupted, isTrue);
    server
      ..intercept = null
      ..devices.single['name'] = 'Renamed meanwhile';
    await repo.feed.firstWhere((feed) => !feed.isInterrupted);
    expect(names(), ['Renamed meanwhile']);
  });
}
