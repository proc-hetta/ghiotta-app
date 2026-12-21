import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/repos/server_store.dart';
import 'package:ghiotta_app/repos/token_store.dart';

import '../helpers.dart';

const _ownToken = '7f0c1f0e-6a55-4c39-9d0f-0d6f1f5a2b11';
const _newToken = 'c2b7a0de-15b4-4d7a-8a57-3f1f6f0f9a22';

class _FakeAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      '{"id":1,"name":"Phone","admin":false,"enabled":true}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  final Server other = (id: '2', url: Uri.parse('http://10.0.0.3:8080'));
  late _FakeAdapter adapter;

  setUp(() {
    adapter = _FakeAdapter();
    FlutterSecureStorage.setMockInitialValues({
      TokenStore.keyOf(testServer): _ownToken,
    });
  });

  test('does not log tokens', () async {
    final talker = silentTalker();
    final repo = fakeApiRepo(adapter, talker: talker);
    addTearDown(repo.dispose);

    await repo.loadAuthToken();
    await repo.client.createAuthorizedDevice(
      const NewAuthorizedDevice(name: 'Phone', admin: false, token: _newToken),
    );

    final logs = talker.history
        .map((log) => log.generateTextMessage())
        .join('\n');
    expect(adapter.requests.single.headers, contains('Authorization'));
    expect(logs, contains('/authorized-devices'));
    expect(logs, isNot(contains(_ownToken)));
    expect(logs, isNot(contains(_newToken)));
  });

  test('has a lasting token for each server', () async {
    final repo = fakeApiRepo(adapter);
    addTearDown(repo.dispose);
    await repo.loadAuthToken();
    expect(repo.authToken, _ownToken);

    repo.setServer(other);
    expect(repo.authToken, isNull);
    // A server announced again meanwhile must not get a second token.
    await Future.wait([repo.loadAuthToken(), repo.loadAuthToken()]);
    final token = repo.authToken;
    expect(token, isNot(_ownToken));
    expect(
      await repo.tokenStore.secureStorage.read(key: TokenStore.keyOf(other)),
      token,
    );

    // Only the address changes.
    repo.setServer((id: other.id, url: Uri.parse('http://10.0.0.9:8080')));
    expect(repo.authToken, token);
    repo.setServer(testServer);
    await repo.loadAuthToken();
    expect(repo.authToken, _ownToken);
  });

  test('a server over HTTPS has a token that no other host gets', () async {
    Server at(String url) => (id: testServer.id, url: Uri.parse(url));

    final repo = fakeApiRepo(adapter);
    addTearDown(repo.dispose);
    repo.setServer(at('https://home.example'));
    await repo.loadAuthToken();
    final token = repo.authToken;
    // The one sent in the clear before is not used anymore.
    expect(token, isNot(_ownToken));

    for (final url in ['http://home.example', 'https://evil.example']) {
      repo.setServer(at(url));
      expect(repo.authToken, isNull);
      await repo.loadAuthToken();
      expect(repo.authToken, isNot(token));
    }
    repo.setServer(at('https://home.example:8443'));
    await repo.loadAuthToken();
    expect(repo.authToken, token);
  });

  test('sends the token to its server only', () async {
    final repo = fakeApiRepo(adapter);
    addTearDown(repo.dispose);
    await repo.loadAuthToken();
    await repo.client.getSelfAuthorizedDevice();
    await repo.dio.getUri<void>(other.url.resolve('/api/v1/devices'));
    expect(
      [
        for (final request in adapter.requests)
          request.headers['Authorization'],
      ],
      ['Bearer $_ownToken', null],
    );
  });

  test('waits longer for what takes the server minutes', () async {
    final repo = fakeApiRepo(adapter);
    addTearDown(repo.dispose);
    repo.dio.options.receiveTimeout = const Duration(seconds: 30);
    await repo.client.getSelfAuthorizedDevice();
    await repo.client
        .commission(
          const CommissionRequest(code: 'MT:1', name: 'Lamp'),
          options: Options(receiveTimeout: const Duration(minutes: 6)),
        )
        .then<void>((_) {}, onError: (_) {});
    expect(
      [for (final request in adapter.requests) request.receiveTimeout],
      [const Duration(seconds: 30), const Duration(minutes: 6)],
    );
    expect(adapter.requests.last.contentType, Headers.jsonContentType);
  });
}
