import 'package:freezed_annotation/freezed_annotation.dart';

import 'text_length.dart';

part 'device_name.freezed.dart';
part 'device_name.g.dart';

/// Body of `PUT /devices/{id}/name`.
@freezed
abstract class DeviceName with _$DeviceName {
  const factory DeviceName({
    /// 1–64 characters.
    required String name,
  }) = _DeviceName;

  factory DeviceName.fromJson(Map<String, dynamic> json) =>
      _$DeviceNameFromJson(json);
}

bool isValidDeviceName(String name) => isLengthWithin(name, 1, 64);
