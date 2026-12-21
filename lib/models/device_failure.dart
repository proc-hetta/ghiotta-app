import 'package:freezed_annotation/freezed_annotation.dart';

import 'device_error_kind.dart';

part 'device_failure.freezed.dart';
part 'device_failure.g.dart';

/// Why applying a preset to one device failed.
@freezed
abstract class DeviceFailure with _$DeviceFailure {
  const factory DeviceFailure({
    @JsonKey(unknownEnumValue: DeviceErrorKind.unknown)
    required DeviceErrorKind kind,
    required String message,
  }) = _DeviceFailure;

  factory DeviceFailure.fromJson(Map<String, dynamic> json) =>
      _$DeviceFailureFromJson(json);
}
