import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// A server, whose [id] stays the same when its address changes.
typedef Server = ({String id, Uri url});

/// Keeps the last server that accepted this device, and where servers may be
/// trusted.
///
/// Anyone on the network can announce the id of a server, but over HTTPS the
/// certificate proves the host. A server that accepted this device over HTTPS
/// is then only trusted at that host.
class ServerStore {
  static const String preference = 'servers';

  final SharedPreferencesWithCache sharedPreferences;

  Server? _remembered;

  /// The last server that accepted this device.
  Server? get remembered => _remembered;

  /// The only trusted host of each server that uses HTTPS, by server id.
  Map<String, String> _secureHosts = const {};

  ServerStore({required this.sharedPreferences}) {
    final json = _decode(sharedPreferences.getString(preference));
    if (json case {
      'remembered': {'id': final String id, 'url': final String url},
    }) {
      final uri = Uri.tryParse(url);
      if (uri != null && uri.host.isNotEmpty) _remembered = (id: id, url: uri);
    }
    if (json case {'secureHosts': final Map<String, dynamic> hosts}) {
      _secureHosts = {
        for (final MapEntry(key: id, value: host) in hosts.entries)
          if (host is String) id: host,
      };
    }
  }

  static Object? _decode(String? json) {
    if (json == null) return null;
    try {
      return jsonDecode(json);
    } on FormatException {
      // As if nothing was stored, rather than an app that can't start.
      return null;
    }
  }

  /// False for a server known to use HTTPS that is now announced without it, or
  /// at another host: it may be someone else, after the token.
  bool isTrusted(Server server) {
    final host = _secureHosts[server.id];
    return host == null ||
        (server.url.isScheme('https') && server.url.host == host);
  }

  /// To be called when [server] accepted this device: it is used at the next
  /// start and, if it uses HTTPS, only trusted at its host from now on.
  Future<void> remember(Server server) async {
    final (:id, :url) = server;
    final isPinned = !url.isScheme('https') || _secureHosts[id] == url.host;
    if (server == _remembered && isPinned) return;
    final secureHosts = {..._secureHosts, if (!isPinned) id: url.host};
    await sharedPreferences.setString(
      preference,
      jsonEncode({
        'remembered': {'id': id, 'url': url.toString()},
        'secureHosts': secureHosts,
      }),
    );
    // Only now, so that a write that failed is tried again.
    _remembered = server;
    _secureHosts = secureHosts;
  }
}
