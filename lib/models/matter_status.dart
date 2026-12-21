import 'package:freezed_annotation/freezed_annotation.dart';

import 'matter_connection_state.dart';
import 'matter_server_info.dart';

part 'matter_status.freezed.dart';
part 'matter_status.g.dart';

/// Response of `GET /matter/status`.
@freezed
abstract class MatterStatus with _$MatterStatus {
  const factory MatterStatus({
    @JsonKey(unknownEnumValue: MatterConnectionState.unknown)
    required MatterConnectionState state,

    /// Why the connection is down, when [state] is `disconnected`.
    String? reason,

    /// Set when [state] is `connected` or `incompatible`.
    MatterServerInfo? server,
  }) = _MatterStatus;

  factory MatterStatus.fromJson(Map<String, dynamic> json) =>
      _$MatterStatusFromJson(json);
}
