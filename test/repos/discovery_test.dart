import 'dart:async';

import 'package:bonsoir/bonsoir.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiotta_app/repos/discovery.dart';

import '../helpers.dart';

class _FakeDiscovery extends Fake implements BonsoirDiscovery {
  final events = StreamController<BonsoirDiscoveryEvent>();
  bool isRunning = false;
  Object? startError;

  @override
  bool get isReady => true;

  @override
  Stream<BonsoirDiscoveryEvent>? get eventStream => events.stream;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> start() async {
    if (startError case final error?) throw error;
    isRunning = true;
  }

  @override
  Future<void> stop() async => isRunning = false;

  void resolve(String id, {String? scheme}) => events.add(
    BonsoirDiscoveryServiceResolvedEvent(
      service: BonsoirService(
        name: 'Home $id',
        type: DiscoveryRepo.serviceType,
        port: 8000,
        hostAddresses: ['fe80::1', '10.0.0.$id'],
        attributes: {'id': id, 'scheme': ?scheme},
      ),
    ),
  );
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late List<_FakeDiscovery> discoveries;
  late FakeLocalNetworkRepo network;
  Object? startError;

  DiscoveryRepo createRepo() {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final repo = DiscoveryRepo(
      talker: silentTalker(),
      localNetworkRepo: network,
      appVisibility: createVisibility(),
      createDiscovery: () {
        discoveries.add(_FakeDiscovery()..startError = startError);
        return discoveries.last;
      },
      restartDelay: const Duration(milliseconds: 20),
    );
    addTearDown(repo.dispose);
    return repo;
  }

  setUp(() {
    discoveries = [];
    startError = null;
    network = FakeLocalNetworkRepo();
  });

  Iterable<bool> running() => discoveries.map((d) => d.isRunning);

  test('finds servers', () async {
    final repo = createRepo();
    await pumpEventQueue();
    discoveries.single
      ..resolve('2')
      ..resolve('3', scheme: 'ftp');
    await pumpEventQueue();
    expect(repo.servers.single.id, '2');
    expect(repo.servers.single.url, Uri.parse('http://10.0.0.2:8000'));
  });

  test('waits for access to the network', () async {
    network.subject.add(null);
    createRepo();
    await pumpEventQueue();
    expect(discoveries, isEmpty);
    network.subject.add(true);
    await pumpEventQueue();
    expect(running(), [true]);
  });

  test('stops while hidden and starts anew when shown', () async {
    final repo = createRepo();
    await pumpEventQueue();
    discoveries.single.resolve('2');
    await pumpEventQueue();

    hideApp();
    await pumpEventQueue();
    expect(running(), [false]);
    showApp();
    await pumpEventQueue();
    expect(running(), [false, true]);
    // Not forgotten until something is found.
    expect(repo.servers.single.id, '2');
    discoveries.last.resolve('3');
    await pumpEventQueue();
    expect(repo.servers.single.id, '3');
  });

  test('starts again after an error', () async {
    createRepo();
    await pumpEventQueue();
    discoveries.single.events.addError(
      PlatformException(code: 'discoveryError', details: 3),
    );
    while (discoveries.length < 2) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    await pumpEventQueue();
    expect(running(), [false, true]);
  });

  test('goes on when a single service has a problem', () async {
    createRepo();
    await pumpEventQueue();
    discoveries.single.events.addError(
      PlatformException(code: 'discoveryError', message: 'Not found'),
    );
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(running(), [true]);
  });

  test('keeps trying when it cannot start, until disposed', () async {
    startError = 'no network';
    final repo = createRepo();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(discoveries.length, greaterThan(2));
    await repo.dispose();
    final attempts = discoveries.length;
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(discoveries, hasLength(attempts));
  });
}
