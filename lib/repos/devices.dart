import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/repos/api.dart';
import 'package:ghiotta_app/repos/app_visibility.dart';
import 'package:rxdart/rxdart.dart';
import 'package:talker/talker.dart';

part 'devices.freezed.dart';

/// The smart devices and presets, as the server last reported them.
@freezed
abstract class DeviceFeed with _$DeviceFeed {
  const factory DeviceFeed({
    /// Null until the first snapshot.
    List<DeviceState>? devices,
    List<Preset>? presets,

    /// Whether the server can reach the devices at all.
    @Default(true) bool isMatterConnected,

    /// Whether the updates stopped. They are retried by themselves.
    @Default(false) bool isInterrupted,
  }) = _DeviceFeed;
}

/// Follows the server's event stream while someone listens to [feed].
class DevicesRepo {
  final Talker talker;
  final ApiRepo apiRepo;
  final AppVisibility appVisibility;
  final Duration retryDelay;

  /// The server writes something at least every 15 seconds.
  final Duration silenceTimeout;

  late final BehaviorSubject<DeviceFeed> _feed = BehaviorSubject.seeded(
    const DeviceFeed(),
    onListen: _connect,
    onCancel: () {
      _disconnect();
      // The next listener may be connected to another server.
      if (!_feed.isClosed) _feed.add(const DeviceFeed());
    },
  );
  late final StreamSubscription<bool> _visibilitySubscription;
  CancelToken? _connection;
  Timer? _retryTimer;

  DevicesRepo({
    required this.talker,
    required this.apiRepo,
    required this.appVisibility,
    this.retryDelay = const Duration(seconds: 5),
    this.silenceTimeout = const Duration(seconds: 40),
  }) {
    _visibilitySubscription = appVisibility.stream.skip(1).listen((isVisible) {
      if (!isVisible) {
        _disconnect();
      } else if (_feed.hasListener) {
        _connect();
      }
    });
  }

  ValueStream<DeviceFeed> get feed => _feed.stream;

  Future<void> dispose() async {
    await _visibilitySubscription.cancel();
    _disconnect();
    await _feed.close();
  }

  void _disconnect() {
    _retryTimer?.cancel();
    _connection?.cancel();
    _connection = null;
  }

  Future<void> _connect() async {
    _disconnect();
    if (!appVisibility.isVisible) return;
    final connection = _connection = CancelToken();
    try {
      final response = await apiRepo.dio.get<ResponseBody>(
        '/api/v1/devices/events',
        cancelToken: connection,
        options: Options(
          responseType: ResponseType.stream,
          receiveTimeout: silenceTimeout,
        ),
      );
      await for (final event in _events(response.data!.stream)) {
        if (connection.isCancelled) return;
        _feed.add(_apply(_feed.value, event));
      }
    } on DioException {
      // Logged by ApiRepo, unless it interrupted the stream.
    } catch (error, stackTrace) {
      if (!connection.isCancelled) {
        talker.handle(error, stackTrace, 'Device events interrupted');
      }
    }
    if (connection.isCancelled) return;
    _feed.add(_feed.value.copyWith(isInterrupted: true));
    _retryTimer = Timer(retryDelay, _connect);
  }

  /// Parses a stream of server-sent events. One that can't be read is skipped.
  Stream<DeviceEvent> _events(Stream<List<int>> bytes) async* {
    var name = '';
    final data = <String>[];
    final lines = bytes
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter());
    await for (final line in lines) {
      if (line.startsWith('event:')) {
        name = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        data.add(line.substring(5));
      } else if (line.isEmpty) {
        if (data.isNotEmpty) {
          DeviceEvent? event;
          try {
            event = DeviceEvent.fromSse(
              name,
              jsonDecode(data.join('\n')) as Map<String, dynamic>,
            );
          } catch (error, stackTrace) {
            talker.handle(error, stackTrace, 'Unreadable device event "$name"');
          }
          if (event != null) yield event;
        }
        name = '';
        data.clear();
      }
    }
  }

  static DeviceFeed _apply(DeviceFeed feed, DeviceEvent event) {
    final devices = feed.devices ?? const [];
    final presets = feed.presets ?? const [];
    return switch (event) {
      DeviceSnapshot(:final connected, :final devices, :final presets) =>
        DeviceFeed(
          devices: devices,
          presets: presets,
          isMatterConnected: connected,
        ),
      DeviceChanged(:final device) => feed.copyWith(
        devices: [...devices.where((d) => d.id != device.id), device],
      ),
      DeviceRemoved(:final id) => feed.copyWith(
        devices: [...devices.where((d) => d.id != id)],
      ),
      ConnectionChanged(:final connected) => feed.copyWith(
        isMatterConnected: connected,
      ),
      PresetChanged(:final preset) => feed.copyWith(
        presets: [...presets.where((p) => p.id != preset.id), preset],
      ),
      PresetRemoved(:final id) => feed.copyWith(
        presets: [...presets.where((p) => p.id != id)],
      ),
      UnknownDeviceEvent() => feed,
    };
  }
}
