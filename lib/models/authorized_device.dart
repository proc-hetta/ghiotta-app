import 'package:freezed_annotation/freezed_annotation.dart';

part 'authorized_device.freezed.dart';
part 'authorized_device.g.dart';

/// A client allowed to use the API. The token is never returned.
@freezed
abstract class AuthorizedDevice with _$AuthorizedDevice {
  const factory AuthorizedDevice({
    required int id,
    required String name,
    required bool admin,
    required bool enabled,
  }) = _AuthorizedDevice;

  factory AuthorizedDevice.fromJson(Map<String, dynamic> json) =>
      _$AuthorizedDeviceFromJson(json);
}
