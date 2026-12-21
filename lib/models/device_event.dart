import 'package:freezed_annotation/freezed_annotation.dart';

import 'device_id.dart';
import 'device_state.dart';
import 'preset.dart';

part 'device_event.freezed.dart';
part 'device_event.g.dart';

/// A message of the `GET /devices/events` server-sent event stream. Its shape
/// is given by the SSE `event:` name, so parse it with [DeviceEvent.fromSse].
///
/// The stream opens with a [DeviceSnapshot]; [seq] increases with every event.
@Freezed(
  unionKey: 'event',
  unionValueCase: FreezedUnionCase.snake,
  fallbackUnion: 'unknown',
)
sealed class DeviceEvent with _$DeviceEvent {
  /// Everything known now: sent first, and again after the stream lagged.
  const factory DeviceEvent.snapshot({
    required int seq,

    /// Whether the server is connected to matterjs-server.
    required bool connected,
    required List<DeviceState> devices,
    required List<Preset> presets,
  }) = DeviceSnapshot;

  /// A device was added or changed.
  const factory DeviceEvent.device({
    required int seq,
    required DeviceState device,
  }) = DeviceChanged;

  /// A device was removed.
  const factory DeviceEvent.removed({required int seq, required DeviceId id}) =
      DeviceRemoved;

  /// The connection to matterjs-server went up or down.
  const factory DeviceEvent.connection({
    required int seq,
    required bool connected,
  }) = ConnectionChanged;

  /// A preset was created or changed.
  const factory DeviceEvent.preset({required int seq, required Preset preset}) =
      PresetChanged;

  /// A preset was deleted.
  const factory DeviceEvent.presetRemoved({required int seq, required int id}) =
      PresetRemoved;

  /// An event added to the server after this app was built: safe to ignore.
  const factory DeviceEvent.unknown({int? seq}) = UnknownDeviceEvent;

  factory DeviceEvent.fromJson(Map<String, dynamic> json) =>
      _$DeviceEventFromJson(json);

  /// Parses one SSE message: [event] is its `event:` field and [data] its
  /// JSON-decoded `data:` field.
  factory DeviceEvent.fromSse(String event, Map<String, dynamic> data) =>
      DeviceEvent.fromJson({...data, 'event': event});
}
