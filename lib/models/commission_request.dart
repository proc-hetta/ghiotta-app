// ignore_for_file: invalid_annotation_target

import 'package:freezed_annotation/freezed_annotation.dart';

import 'wifi_credentials.dart';

part 'commission_request.freezed.dart';
part 'commission_request.g.dart';

/// Whether the server accepts [code]: a QR payload, an 11 or 21-digit pairing
/// code or an 8-digit setup PIN. Dashes and spaces between digits are ignored.
bool isValidMatterCode(String code) {
  final trimmed = code.trim();
  return RegExp(r'^MT:\S+$').hasMatch(trimmed) ||
      RegExp(r'^(\d{8}|\d{11}|\d{21})$')
          .hasMatch(trimmed.replaceAll(RegExp('[- ]'), ''));
}

/// Body of `POST /matter/commission`.
@freezed
abstract class CommissionRequest with _$CommissionRequest {
  @JsonSerializable(includeIfNull: false)
  const factory CommissionRequest({
    /// A QR payload (`MT:…`), an 11 or 21-digit manual pairing code, or an
    /// 8-digit setup PIN (IP network only).
    required String code,

    /// 1–60 characters. Given as is to a single device, as "name 1",
    /// "name 2", … in endpoint order to more.
    String? name,

    /// Stored and given to Wi-Fi devices commissioned over BLE.
    WifiCredentials? wifi,

    /// A Thread operational dataset, as hex.
    String? threadDataset,

    /// Only with a setup PIN: the device's address, to skip discovery.
    String? ipAddress,
  }) = _CommissionRequest;

  factory CommissionRequest.fromJson(Map<String, dynamic> json) =>
      _$CommissionRequestFromJson(json);
}
