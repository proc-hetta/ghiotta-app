import 'package:freezed_annotation/freezed_annotation.dart';

part 'matter_server_info.freezed.dart';
part 'matter_server_info.g.dart';

/// What matterjs-server reports about itself.
@freezed
abstract class MatterServerInfo with _$MatterServerInfo {
  const factory MatterServerInfo({
    required int schemaVersion,
    required int minSupportedSchemaVersion,
    String? sdkVersion,

    /// 16-digit hex string.
    String? fabricId,

    /// 16-digit hex string.
    String? compressedFabricId,
    required bool wifiCredentialsSet,
    required bool threadCredentialsSet,
    required bool bluetoothEnabled,
  }) = _MatterServerInfo;

  factory MatterServerInfo.fromJson(Map<String, dynamic> json) =>
      _$MatterServerInfoFromJson(json);
}
