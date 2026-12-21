import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:permission_handler/permission_handler.dart' as permissions;
import 'package:rxdart/rxdart.dart';
import 'package:talker/talker.dart';

/// Whether the app may use the local network: since Android 17 the user has to
/// allow it, or connections time out and mDNS finds nothing. iOS asks by itself
/// and doesn't tell the answer.
class LocalNetworkRepo {
  static const _permission = permissions.Permission.accessLocalNetwork;

  final Talker talker;
  final Future<int> Function() androidSdk;
  late final AppLifecycleListener _lifecycleListener;
  bool _isAsking = false;

  final BehaviorSubject<bool?> _accessStreamController = BehaviorSubject.seeded(
    null,
  );

  /// Null until the user answers.
  ValueStream<bool?> get accessStream => _accessStreamController.stream;

  LocalNetworkRepo({required this.talker, this.androidSdk = _androidSdk}) {
    // It may have been allowed in the settings.
    _lifecycleListener = AppLifecycleListener(onResume: _refresh);
    _ask(canOpenSettings: false);
  }

  static Future<int> _androidSdk() async =>
      (await DeviceInfoPlugin().androidInfo).version.sdkInt;

  Future<void> dispose() async {
    _lifecycleListener.dispose();
    await _accessStreamController.close();
  }

  /// Asks the user, or opens the settings when the system no longer lets the
  /// app ask.
  Future<void> request() => _ask(canOpenSettings: true);

  Future<void> openSettings() => permissions.openAppSettings();

  Future<void> _ask({required bool canOpenSettings}) async {
    if (_isAsking) return;
    _isAsking = true;
    try {
      await _publish(() async {
        // Someone who refuses just now shouldn't land in the settings.
        final couldAsk = await _permission.shouldShowRequestRationale;
        final status = await _permission.request();
        if (canOpenSettings && !couldAsk && status.isPermanentlyDenied) {
          await openSettings();
        }
        return status.isGranted;
      });
    } finally {
      _isAsking = false;
    }
  }

  Future<void> _refresh() async {
    // Android stops the app when access is taken away.
    if (_isAsking || accessStream.value != false) return;
    await _publish(() => _permission.isGranted);
  }

  Future<void> _publish(Future<bool> Function() read) async {
    var access = true;
    try {
      // For older versions the library says denied.
      if (!kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android &&
          await androidSdk() >= 37) {
        access = await read();
      }
    } catch (error, stackTrace) {
      // The connection itself will tell.
      talker.handle(error, stackTrace, "Can't ask for the local network");
    }
    if (_accessStreamController.isClosed) return;
    if (!access) talker.warning('No access to the local network');
    _accessStreamController.add(access);
  }
}
