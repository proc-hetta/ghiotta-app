import 'package:freezed_annotation/freezed_annotation.dart';

import 'device_failure.dart';
import 'device_id.dart';

part 'device_result.freezed.dart';
part 'device_result.g.dart';

/// Outcome of applying a preset to one device.
@freezed
abstract class DeviceResult with _$DeviceResult {
  const factory DeviceResult({
    required DeviceId id,

    /// Null when the device accepted the preset.
    DeviceFailure? error,
  }) = _DeviceResult;

  factory DeviceResult.fromJson(Map<String, dynamic> json) =>
      _$DeviceResultFromJson(json);
}
