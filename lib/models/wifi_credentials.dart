import 'package:freezed_annotation/freezed_annotation.dart';

part 'wifi_credentials.freezed.dart';
part 'wifi_credentials.g.dart';

/// Wi-Fi network given to devices commissioned over BLE.
@freezed
abstract class WifiCredentials with _$WifiCredentials {
  const factory WifiCredentials({
    /// 1–32 characters.
    required String ssid,
    required String password,
  }) = _WifiCredentials;

  factory WifiCredentials.fromJson(Map<String, dynamic> json) =>
      _$WifiCredentialsFromJson(json);
}
