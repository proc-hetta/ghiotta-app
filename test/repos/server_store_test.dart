import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghiotta_app/repos/server_store.dart';

import '../helpers.dart';

class _FailingOnce extends FakePreferences {
  final errors = [StateError('full')];

  @override
  Future<void> setString(String key, String value) async {
    if (errors.isNotEmpty) throw errors.removeLast();
    await super.setString(key, value);
  }
}

void main() {
  final Server secure = (id: '1', url: Uri.parse('https://home.example'));
  final Server other = (id: '2', url: Uri.parse('http://10.0.0.3:8080'));

  Server at(String url) => (id: secure.id, url: Uri.parse(url));

  test('remembers the last server', () async {
    final preferences = FakePreferences();
    final store = ServerStore(sharedPreferences: preferences);
    expect(store.remembered, isNull);
    await store.remember(secure);
    await store.remember(other);
    expect(store.remembered, other);
    expect(ServerStore(sharedPreferences: preferences).remembered, other);
    expect(jsonDecode(preferences.values[ServerStore.preference]!), {
      'remembered': {'id': '2', 'url': 'http://10.0.0.3:8080'},
      'secureHosts': {'1': 'home.example'},
    });
  });

  test('only trusts a server over HTTPS where it accepted', () async {
    final preferences = FakePreferences();
    final store = ServerStore(sharedPreferences: preferences);
    expect(store.isTrusted(at('http://10.0.0.2:8080')), isTrue);
    await store.remember(secure);

    // Also after another one was used, and a restart.
    await store.remember(other);
    final restarted = ServerStore(sharedPreferences: preferences);
    for (final store in [store, restarted]) {
      expect(store.isTrusted(secure), isTrue);
      expect(store.isTrusted(at('https://home.example:8443')), isTrue);
      expect(store.isTrusted(at('http://home.example')), isFalse);
      expect(store.isTrusted(at('https://evil.example')), isFalse);
      expect(store.isTrusted(other), isTrue);
    }
  });

  test('tries again to write after a failure', () async {
    final preferences = _FailingOnce();
    final store = ServerStore(sharedPreferences: preferences);
    await expectLater(store.remember(secure), throwsStateError);
    await store.remember(secure);
    expect(ServerStore(sharedPreferences: preferences).remembered, secure);
  });

  test('keeps the hosts when only the remembered server is unreadable', () {
    final preferences = FakePreferences()
      ..values[ServerStore.preference] =
          '{"remembered":7,"secureHosts":{"1":"home.example","2":3}}';
    final store = ServerStore(sharedPreferences: preferences);
    expect(store.remembered, isNull);
    expect(store.isTrusted(at('http://home.example')), isFalse);
    expect(store.isTrusted(other), isTrue);
  });

  for (final json in [
    'broken',
    '[]',
    '{"remembered":null,"secureHosts":3}',
    '{"remembered":{"id":"1","url":"nowhere"}}',
    '{"remembered":{"id":"1"}}',
    '{"remembered":{"id":"1","url":"http://"}}',
    '{"remembered":{"id":1,"url":"http://10.0.0.2"}}',
  ]) {
    test('starts without a server from $json', () {
      final preferences = FakePreferences()
        ..values[ServerStore.preference] = json;
      final store = ServerStore(sharedPreferences: preferences);
      expect(store.remembered, isNull);
      expect(store.isTrusted(secure), isTrue);
    });
  }
}
