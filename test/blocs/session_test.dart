import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiotta_app/blocs/session.dart';
import 'package:ghiotta_app/repos/api.dart';
import 'package:ghiotta_app/repos/discovery.dart';
import 'package:ghiotta_app/repos/server_store.dart';
import 'package:rxdart/rxdart.dart';

import '../helpers.dart';

class _FakeDiscoveryRepo extends Fake implements DiscoveryRepo {
  final subject = BehaviorSubject<List<DiscoveredServer>>.seeded(const []);

  @override
  ValueStream<List<DiscoveredServer>> get serversStream => subject.stream;

  @override
  List<DiscoveredServer> get servers => subject.value;

  void find(Server server) => announce([server]);

  void announce(List<Server> servers) => subject.add([
    for (final (:id, :url) in servers)
      DiscoveredServer(id: id, name: 'Home $id', url: url),
  ]);
}

class _FakeAdapter implements HttpClientAdapter {
  Future<ResponseBody> Function(RequestOptions options) respond = (_) async =>
      _device();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => respond(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int status, String body) => ResponseBody.fromString(
  body,
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

ResponseBody _device({bool admin = false, bool enabled = true}) =>
    _json(200, '{"id":1,"name":"Phone","admin":$admin,"enabled":$enabled}');

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

  final server = testServer;
  final Server moved = (id: '1', url: Uri.parse('http://10.0.0.3:8080'));
  final Server other = (id: '2', url: Uri.parse('http://10.0.0.4:8080'));
  late FakePreferences preferences;
  late _FakeAdapter adapter;
  late _FakeDiscoveryRepo discovery;
  late FakeLocalNetworkRepo network;
  late ServerStore store;
  late ApiRepo repo;

  SessionBloc createBloc({
    Duration? retryDelay,
    Duration? refreshDelay,
    Duration? checkTimeout,
  }) {
    store = ServerStore(sharedPreferences: preferences);
    repo = fakeApiRepo(adapter, serverStore: store);
    final bloc = SessionBloc(
      apiRepo: repo,
      serverStore: store,
      discoveryRepo: discovery,
      localNetworkRepo: network,
      appVisibility: createVisibility(),
      retryDelay: retryDelay ?? const Duration(minutes: 1),
      refreshDelay: refreshDelay ?? const Duration(minutes: 1),
      checkTimeout: checkTimeout ?? const Duration(minutes: 1),
    );
    addTearDown(repo.dispose);
    addTearDown(bloc.close);
    return bloc;
  }

  Future<SessionState> settle(SessionBloc bloc) => bloc.stream.firstWhere(
    (state) => state is! SessionConnecting && state is! SessionSearching,
  );

  setUp(() {
    preferences = FakePreferences();
    FlutterSecureStorage.setMockInitialValues({});
    adapter = _FakeAdapter();
    discovery = _FakeDiscoveryRepo();
    network = FakeLocalNetworkRepo();
    addTearDown(discovery.subject.close);
  });

  test('searches until a server is found', () async {
    final bloc = createBloc();
    await pumpEventQueue();
    expect(bloc.state, isA<SessionSearching>());

    discovery.find(server);
    expect(await settle(bloc), isA<SessionAuthenticated>());
  });

  test('waits for access to the local network', () async {
    preferences = FakePreferences(server);
    var checks = 0;
    adapter.respond = (_) async {
      checks++;
      return _device();
    };
    network.subject.add(null);
    final bloc = createBloc();
    await pumpEventQueue();
    expect(bloc.state, SessionState.connecting(server));
    expect(checks, 0);

    network.subject.add(false);
    expect(await settle(bloc), const SessionState.networkDenied());
    bloc.add(const SessionEvent.networkAccessRequested());
    await pumpEventQueue();
    expect(network.requests, 1);
    expect(checks, 0);

    network.subject.add(true);
    expect(await settle(bloc), isA<SessionAuthenticated>());
    expect(checks, 1);
  });

  test('restores the stored server', () async {
    preferences = FakePreferences(server);
    final bloc = createBloc();
    expect(bloc.state, SessionState.connecting(server));
    expect(await settle(bloc), isA<SessionAuthenticated>());
  });

  test('connecting stores the server and sends a generated token', () async {
    late RequestOptions request;
    adapter.respond = (options) async {
      request = options;
      return _device();
    };
    discovery.find(server);
    final bloc = createBloc();
    expect(await settle(bloc), isA<SessionAuthenticated>());
    expect(request.uri, server.url.resolve('/api/v1/authorized-devices/self'));
    expect(request.headers['Authorization'], 'Bearer ${repo.authToken}');
    expect(repo.authToken, isNotNull);
    await pumpEventQueue();
    expect(jsonDecode(preferences.values[ServerStore.preference]!), {
      'remembered': {'id': server.id, 'url': server.url.toString()},
      'secureHosts': <String, String>{},
    });
  });

  test('recovers from unreadable preferences, with the same token', () async {
    discovery.find(server);
    await settle(createBloc());
    await pumpEventQueue();
    final token = repo.authToken;
    final written = preferences.values[ServerStore.preference]!;

    preferences.values[ServerStore.preference] = written.substring(5);
    final bloc = createBloc();
    expect(bloc.state, const SessionState.searching());
    expect(await settle(bloc), isA<SessionAuthenticated>());
    expect(repo.authToken, token);
    await pumpEventQueue();
    expect(preferences.values[ServerStore.preference], written);
  });

  for (final status in [401, 403]) {
    test('is unauthorized on a $status', () async {
      adapter.respond = (_) async => _json(status, '{}');
      discovery.find(server);
      final bloc = createBloc();
      expect(await settle(bloc), SessionState.unauthorized(server));
    });
  }

  test('is unauthorized when the device is disabled', () async {
    adapter.respond = (_) async => _device(enabled: false);
    discovery.find(server);
    final bloc = createBloc();
    expect(await settle(bloc), SessionState.unauthorized(server));
  });

  test('fails when the server is unreachable, then recovers', () async {
    adapter.respond = (options) async => throw DioException.connectionError(
      requestOptions: options,
      reason: 'unreachable',
    );
    discovery.find(server);
    final bloc = createBloc();
    expect(await settle(bloc), isA<SessionFailed>());

    adapter.respond = (_) async => _device();
    bloc.add(const SessionEvent.checkRequested());
    expect(await settle(bloc), isA<SessionAuthenticated>());
  });

  test('ends when a later request is rejected', () async {
    discovery.find(server);
    final bloc = createBloc();
    await settle(bloc);

    adapter.respond = (_) async => _json(401, '{}');
    final settled = settle(bloc);
    await expectLater(repo.client.getDevices(), throwsA(isA<DioException>()));
    expect(await settled, SessionState.unauthorized(server));
  });

  test('checks again when an admin action is forbidden', () async {
    adapter.respond = (_) async => _device(admin: true);
    discovery.find(server);
    final bloc = createBloc();
    await settle(bloc);

    adapter.respond = (options) async =>
        options.path.endsWith('/self') ? _device() : _json(403, '{}');
    final settled = settle(bloc);
    await expectLater(
      repo.client.getAuthorizedDevices(),
      throwsA(isA<DioException>()),
    );
    expect((await settled as SessionAuthenticated).device.admin, isFalse);

    // Not an admin anymore: another 403 is no news.
    final states = <SessionState>[];
    final subscription = bloc.stream.listen(states.add);
    addTearDown(subscription.cancel);
    await expectLater(
      repo.client.getAuthorizedDevices(),
      throwsA(isA<DioException>()),
    );
    await pumpEventQueue();
    expect(states, isEmpty);
  });

  group('privileges given by an admin', () {
    late SessionBloc bloc;
    late List<SessionState> states;

    Future<void> connect({Duration? refreshDelay}) async {
      discovery.find(server);
      bloc = createBloc(refreshDelay: refreshDelay);
      await settle(bloc);
      expect(bloc.state.isAdmin, isFalse);
      states = [];
      final subscription = bloc.stream.listen(states.add);
      addTearDown(subscription.cancel);
    }

    test('show up while the app is open', () async {
      await connect(refreshDelay: const Duration(milliseconds: 20));
      adapter.respond = (_) async => _device(admin: true);
      await bloc.stream.first;
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(states.single.isAdmin, isTrue);
    });

    test('show up when the app is shown again', () async {
      await connect();
      hideApp();
      await pumpEventQueue();
      adapter.respond = (_) async => _device(admin: true);
      showApp();
      await pumpEventQueue();
      expect(states.single.isAdmin, isTrue);
    });
  });

  test('a session survives a server that stops answering', () async {
    discovery.find(server);
    final bloc = createBloc(refreshDelay: const Duration(milliseconds: 20));
    final session = await settle(bloc);
    var requests = 0;
    adapter.respond = (_) async {
      requests++;
      return _json(500, '{}');
    };
    while (requests < 3) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(bloc.state, session);

    // Until it says that this device was removed.
    adapter.respond = (_) async => _json(401, '{}');
    expect(await settle(bloc), SessionState.unauthorized(server));
  });

  test('checks again when a failed server is announced again', () async {
    adapter.respond = (_) async => _json(500, '{}');
    discovery.find(server);
    final bloc = createBloc();
    expect(await settle(bloc), isA<SessionFailed>());

    adapter.respond = (_) async => _device();
    discovery.subject.add(const []);
    discovery.find(server);
    expect(await settle(bloc), isA<SessionAuthenticated>());
  });

  test('stays connected when the server is no longer announced', () async {
    discovery.find(server);
    final bloc = createBloc();
    final state = await settle(bloc);
    final token = repo.authToken;

    discovery.subject.add(const []);
    await pumpEventQueue();
    // Announced again at the same address: nothing to do.
    discovery.find(server);
    await pumpEventQueue();
    expect(bloc.state, same(state));

    // Same token at a new address, so no new authorization is needed.
    discovery.find(moved);
    expect((await settle(bloc) as SessionAuthenticated).server, moved);
    expect(repo.authToken, token);
  });

  test('a new address supersedes a check in progress', () async {
    final slow = Completer<ResponseBody>();
    adapter.respond = (options) => options.uri.host == server.url.host
        ? slow.future
        : Future.value(_device());
    preferences = FakePreferences(server);
    final bloc = createBloc();
    await pumpEventQueue();
    discovery.find(moved);
    final state = await settle(bloc);

    slow.complete(_json(500, '{}'));
    await pumpEventQueue();
    // The late failure of the old address is ignored.
    expect((state as SessionAuthenticated).server, moved);
    expect(bloc.state, state);
  });

  test('retries every 5 seconds by default', () async {
    store = ServerStore(sharedPreferences: preferences);
    repo = fakeApiRepo(adapter, serverStore: store);
    addTearDown(repo.dispose);
    final bloc = SessionBloc(
      apiRepo: repo,
      serverStore: store,
      discoveryRepo: discovery,
      localNetworkRepo: network,
      appVisibility: createVisibility(),
    );
    addTearDown(bloc.close);
    expect(bloc.retryDelay, const Duration(seconds: 5));
  });

  for (final (name, status) in [('unauthorized', 401), ('failed', 500)]) {
    test('keeps checking while $name, until accepted', () async {
      var requests = 0;
      adapter.respond = (_) async =>
          ++requests < 4 ? _json(status, '{}') : _device();
      discovery.find(server);
      final bloc = createBloc(retryDelay: const Duration(milliseconds: 20));
      await settle(bloc);
      final states = <SessionState>[];
      final subscription = bloc.stream.listen(states.add);
      addTearDown(subscription.cancel);

      await bloc.stream.firstWhere((state) => state is SessionAuthenticated);
      expect(requests, 4);
      // Never back to connecting, or the page would flicker.
      expect(states, isNot(contains(isA<SessionConnecting>())));

      // Once authenticated the checks are less frequent.
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(requests, 4);
    });
  }

  test('retries when the server never answers', () async {
    adapter.respond = (_) => Completer<ResponseBody>().future;
    discovery.find(server);
    final bloc = createBloc(
      retryDelay: const Duration(milliseconds: 20),
      checkTimeout: const Duration(milliseconds: 50),
    );
    expect(await settle(bloc), isA<SessionFailed>());

    adapter.respond = (_) async => _device();
    await bloc.stream.firstWhere((state) => state is SessionAuthenticated);
  });

  test('an outdated check does not replace a newer result', () async {
    var requests = 0;
    adapter.respond = (_) => switch (++requests) {
      1 => Future.value(_json(500, '{}')),
      2 => Completer<ResponseBody>().future,
      _ => Future.value(_json(401, '{}')),
    };
    discovery.find(server);
    final bloc = createBloc(
      retryDelay: const Duration(milliseconds: 20),
      checkTimeout: const Duration(milliseconds: 600),
    );
    expect(await settle(bloc), isA<SessionFailed>());
    while (requests < 2) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }

    discovery.subject.add(const []);
    discovery.find(server);
    expect(await settle(bloc), SessionState.unauthorized(server));
    final states = <SessionState>[];
    final subscription = bloc.stream.listen(states.add);
    addTearDown(subscription.cancel);
    // The second check times out in the meantime.
    await Future<void>.delayed(const Duration(milliseconds: 800));
    expect(states, isEmpty);
  });

  test('a server announced twice is checked once', () async {
    var requests = 0;
    adapter.respond = (_) async {
      requests++;
      return _device();
    };
    final bloc = createBloc();
    await pumpEventQueue();
    discovery
      ..find(server)
      ..find(server);
    await settle(bloc);
    await pumpEventQueue();
    expect(requests, 1);
  });

  test('checks nothing while hidden, and at once when shown', () async {
    var requests = 0;
    adapter.respond = (_) async {
      requests++;
      return _json(401, '{}');
    };
    discovery.find(server);
    final bloc = createBloc(retryDelay: const Duration(milliseconds: 100));
    await settle(bloc);

    hideApp();
    await pumpEventQueue();
    final before = requests;
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(requests, before);
    expect(bloc.state, SessionState.unauthorized(server));

    adapter.respond = (_) async => _device();
    showApp();
    expect(
      await settle(bloc).timeout(const Duration(milliseconds: 90)),
      isA<SessionAuthenticated>(),
    );
  });

  test('checks again when resumed after being detached', () async {
    adapter.respond = (_) async => _json(401, '{}');
    discovery.find(server);
    final bloc = createBloc();
    await settle(bloc);

    hideApp();
    binding.handleAppLifecycleStateChanged(AppLifecycleState.detached);
    await pumpEventQueue();
    adapter.respond = (_) async => _device();
    // This transition has no onShow.
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(bloc.state, isA<SessionAuthenticated>());
  });

  test('a check in progress when hidden is dropped', () async {
    adapter.respond = (_) async => _json(401, '{}');
    discovery.find(server);
    final bloc = createBloc(
      retryDelay: const Duration(milliseconds: 20),
      checkTimeout: const Duration(milliseconds: 100),
    );
    await settle(bloc);
    var requests = 0;
    adapter.respond = (_) {
      requests++;
      return Completer<ResponseBody>().future;
    };
    while (requests < 1) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }

    hideApp();
    addTearDown(showApp);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    expect(bloc.state, SessionState.unauthorized(server));
    expect(requests, 1);
  });

  test('a slow check is not interrupted by a retry', () async {
    adapter.respond = (_) async => _json(500, '{}');
    discovery.find(server);
    final bloc = createBloc(retryDelay: const Duration(milliseconds: 20));
    await settle(bloc);

    var requests = 0;
    final slow = Completer<ResponseBody>();
    adapter.respond = (_) {
      requests++;
      return slow.future;
    };
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(requests, 1);

    slow.complete(_device());
    expect(await settle(bloc), isA<SessionAuthenticated>());
  });

  group('with several servers', () {
    /// What each server was sent, by host.
    late Map<String, Set<Object?>> tokens;
    late Map<String, int> statuses;

    setUp(() {
      tokens = {};
      statuses = {};
      adapter.respond = (options) async {
        final host = options.uri.host;
        (tokens[host] ??= {}).add(options.headers['Authorization']);
        return switch (statuses[host]) {
          final status? => _json(status, '{}'),
          null => _device(),
        };
      };
    });

    test('never shows one the token of another', () async {
      preferences = FakePreferences(server);
      statuses[server.url.host] = 500;
      statuses[other.url.host] = 401;
      final bloc = createBloc();
      expect(await settle(bloc), isA<SessionFailed>());
      final token = repo.authToken;

      discovery.find(other);
      expect(await settle(bloc), SessionState.unauthorized(other));
      expect(repo.authToken, isNot(token));
      expect(tokens[server.url.host], {'Bearer $token'});
      expect(tokens[other.url.host], {'Bearer ${repo.authToken}'});
      // Not remembered until it accepts this device.
      expect(store.remembered, server);

      // The known one is back, with its old token.
      statuses.clear();
      discovery.announce([other, server]);
      expect((await settle(bloc) as SessionAuthenticated).server, server);
      expect(repo.authToken, token);
      expect(tokens[server.url.host], {'Bearer $token'});
    });

    test('an unknown one does not take over', () async {
      discovery.find(server);
      final bloc = createBloc();
      final state = await settle(bloc);
      discovery.announce([other, server]);
      discovery.announce([other]);
      await pumpEventQueue();
      expect(bloc.state, state);
      expect(tokens[other.url.host], isNull);
    });

    test('ignores an impostor of one that uses HTTPS', () async {
      final Server secure = (id: '1', url: Uri.parse('https://home.example'));
      final Server impostor = (id: '1', url: Uri.parse('http://10.0.0.66'));
      preferences = FakePreferences(secure);
      statuses[secure.url.host] = 500;
      final bloc = createBloc(retryDelay: const Duration(milliseconds: 20));
      discovery.find(impostor);
      expect(await settle(bloc), isA<SessionFailed>());
      await Future<void>.delayed(const Duration(milliseconds: 100));

      statuses.clear();
      discovery.announce([impostor, secure]);
      expect((await settle(bloc) as SessionAuthenticated).server, secure);
      expect(tokens.keys, [secure.url.host]);
      expect(repo.server, secure);
    });

    test('tries the others in turn until one answers', () async {
      final Server last = (id: '3', url: Uri.parse('http://10.0.0.5:8080'));
      statuses[server.url.host] = statuses[other.url.host] = 500;
      discovery.announce([server, other, last]);
      final bloc = createBloc(retryDelay: const Duration(milliseconds: 20));
      final state = await bloc.stream.firstWhere(
        (state) => state is SessionAuthenticated,
      );
      expect((state as SessionAuthenticated).server, last);
    });

    test('keeps the same token after a restart', () async {
      statuses[server.url.host] = 401;
      discovery.find(server);
      await settle(createBloc());
      final token = repo.authToken;
      await settle(createBloc());
      expect(repo.authToken, token);
      expect(tokens[server.url.host], {'Bearer $token'});
    });
  });
}
