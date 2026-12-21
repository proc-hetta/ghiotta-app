// ignore_for_file: invalid_annotation_target

import 'package:freezed_annotation/freezed_annotation.dart';

part 'patch_authorized_device.freezed.dart';
part 'patch_authorized_device.g.dart';

/// Body of `PATCH /authorized-devices/{id}`: only the fields given change.
@freezed
abstract class PatchAuthorizedDevice with _$PatchAuthorizedDevice {
  @JsonSerializable(includeIfNull: false)
  const factory PatchAuthorizedDevice({
    /// 5–30 characters.
    String? name,
    bool? admin,
    bool? enabled,
  }) = _PatchAuthorizedDevice;

  factory PatchAuthorizedDevice.fromJson(Map<String, dynamic> json) =>
      _$PatchAuthorizedDeviceFromJson(json);
}
