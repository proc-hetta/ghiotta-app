import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiotta_app/repos/token_store.dart';

import '../helpers.dart';

class _FailingOnce extends Fake implements FlutterSecureStorage {
  final values = {TokenStore.keyOf(testServer): _token};
  bool hasFailed = false;

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (!hasFailed) {
      hasFailed = true;
      throw StateError('locked');
    }
    return values[key];
  }
}

const _token = '7f0c1f0e-6a55-4c39-9d0f-0d6f1f5a2b11';

void main() {
  test('tries again after a failure, without a new token', () async {
    final store = TokenStore(secureStorage: _FailingOnce());
    await expectLater(store.load(testServer), throwsStateError);
    expect(await store.load(testServer), _token);
  });

  test('replaces what is not a token', () async {
    final key = TokenStore.keyOf(testServer);
    FlutterSecureStorage.setMockInitialValues({key: 'broken'});
    final store = TokenStore();
    final token = await store.load(testServer);
    expect(token, isNot('broken'));
    expect(await store.secureStorage.read(key: key), token);
  });
}
