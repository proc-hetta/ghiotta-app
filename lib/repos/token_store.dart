import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:ghiotta_app/repos/server_store.dart';
import 'package:uuid/uuid.dart';
import 'package:uuid/validation.dart';

/// Keeps a token for each server, so that none ever sees the one of another.
class TokenStore {
  final FlutterSecureStorage secureStorage;

  /// By [keyOf]. Shared, so that two loads can't generate different tokens.
  final Map<String, Future<String>> _tokens = {};

  TokenStore({
    this.secureStorage = const FlutterSecureStorage(
      // Not in backups, nor on other devices.
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device,
      ),
    ),
  });

  /// Where the token for [server] is stored. Over HTTPS the certificate proves
  /// the host, so the token belongs to the host too.
  static String keyOf(Server server) => switch (server) {
    (:final id, :final url) when url.isScheme('https') =>
      'token_${id}_${url.host}',
    (:final id, url: _) => 'token_$id',
  };

  /// Reads the token for [server], or generates it: an admin then has to
  /// authorize it (`POST /authorized-devices`) before the server accepts it.
  Future<String> load(Server server) async {
    final key = keyOf(server);
    try {
      return await (_tokens[key] ??= _readOrGenerate(key));
    } catch (_) {
      // Tries again next time.
      _tokens.remove(key)?.ignore();
      rethrow;
    }
  }

  Future<String> _readOrGenerate(String key) async {
    final stored = await secureStorage.read(key: key);
    if (stored != null && UuidValidation.isValidUUID(fromString: stored)) {
      return stored;
    }
    final token = const Uuid().v4();
    await secureStorage.write(key: key, value: token);
    return token;
  }
}
