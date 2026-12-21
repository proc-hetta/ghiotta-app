import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:rxdart/rxdart.dart';

/// Whether the app is on screen. Android blocks the network of apps in the
/// background, so that whatever uses it has to stop and start again.
class AppVisibility {
  final BehaviorSubject<bool> _controller = BehaviorSubject.seeded(true);
  late final AppLifecycleListener _listener;

  AppVisibility() {
    _listener = AppLifecycleListener(
      onHide: () => _set(false),
      onShow: () => _set(true),
      // An app resumed after being detached gets no onShow.
      onResume: () => _set(true),
    );
  }

  ValueStream<bool> get stream => _controller.stream;
  bool get isVisible => stream.value;

  Future<void> dispose() async {
    _listener.dispose();
    await _controller.close();
  }

  void _set(bool isVisible) {
    if (isVisible != this.isVisible) _controller.add(isVisible);
  }
}
