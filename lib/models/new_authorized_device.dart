import 'package:freezed_annotation/freezed_annotation.dart';

import 'text_length.dart';

part 'new_authorized_device.freezed.dart';
part 'new_authorized_device.g.dart';

/// Body of `POST /authorized-devices`.
@freezed
abstract class NewAuthorizedDevice with _$NewAuthorizedDevice {
  const factory NewAuthorizedDevice({
    /// 5–30 characters.
    required String name,
    required bool admin,

    /// A UUID: the bearer token the new device will use.
    required String token,
  }) = _NewAuthorizedDevice;

  factory NewAuthorizedDevice.fromJson(Map<String, dynamic> json) =>
      _$NewAuthorizedDeviceFromJson(json);
}

bool isValidAuthorizedDeviceName(String name) => isLengthWithin(name, 5, 30);
