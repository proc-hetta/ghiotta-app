import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiotta_app/repos/local_network.dart';
import 'package:permission_handler/permission_handler.dart';

import '../helpers.dart';

/// How the library talks to Android.
const _channel = MethodChannel('flutter.baseflow.com/permissions/methods');

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late List<String> calls;
  late PermissionStatus status;
  late bool rationale;
  Object? error;

  setUp(() {
    calls = [];
    status = .granted;
    rationale = false;
    error = null;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (
      call,
    ) async {
      calls.add(call.method);
      if (error case final error?) throw error;
      return switch (call.method) {
        'shouldShowRequestPermissionRationale' => rationale,
        'requestPermissions' => {
          Permission.accessLocalNetwork.value: status.index,
        },
        'checkPermissionStatus' => status.index,
        _ => true,
      };
    });
  });

  LocalNetworkRepo createRepo({int sdk = 37}) {
    final repo = LocalNetworkRepo(
      talker: silentTalker(),
      androidSdk: () async => sdk,
    );
    addTearDown(repo.dispose);
    return repo;
  }

  Future<void> resume() {
    binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    return pumpEventQueue();
  }

  test('asks at once', () async {
    final repo = createRepo();
    expect(repo.accessStream.value, isNull);
    await pumpEventQueue();
    expect(repo.accessStream.value, isTrue);
    await resume();
    expect(calls, contains('requestPermissions'));
    expect(calls, isNot(contains('checkPermissionStatus')));
  });

  test('notices when it is allowed in the settings', () async {
    status = .denied;
    final repo = createRepo();
    // The dialog of the system interrupts the app.
    await resume();
    expect(repo.accessStream.value, isFalse);
    status = .granted;
    await resume();
    expect(repo.accessStream.value, isTrue);
  });

  test('opens the settings only when the system does not ask', () async {
    status = .permanentlyDenied;
    final repo = createRepo();
    await pumpEventQueue();
    expect(calls, isNot(contains('openAppSettings')));

    // Refused just now, for the second time.
    rationale = true;
    await repo.request();
    expect(calls, isNot(contains('openAppSettings')));

    rationale = false;
    await repo.request();
    expect(calls, contains('openAppSettings'));
    expect(repo.accessStream.value, isFalse);
  });

  test('tries anyway when it cannot ask', () async {
    error = PlatformException(code: 'error');
    final repo = createRepo();
    await pumpEventQueue();
    expect(repo.accessStream.value, isTrue);
  });

  test('has nothing to ask before Android 17', () async {
    status = .denied;
    final repo = createRepo(sdk: 36);
    await pumpEventQueue();
    expect(repo.accessStream.value, isTrue);
    expect(calls, isEmpty);
  });

  test('has nothing to ask on other systems', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final repo = createRepo();
    await pumpEventQueue();
    expect(repo.accessStream.value, isTrue);
    expect(calls, isEmpty);
  });
}
