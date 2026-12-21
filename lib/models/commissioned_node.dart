import 'package:freezed_annotation/freezed_annotation.dart';

import 'device_state.dart';

part 'commissioned_node.freezed.dart';
part 'commissioned_node.g.dart';

/// Response of `POST /matter/commission`.
@freezed
abstract class CommissionedNode with _$CommissionedNode {
  const factory CommissionedNode({
    required int nodeId,
    required List<DeviceState> devices,

    /// True when the requested name was taken and the devices were left
    /// unnamed.
    required bool nameConflict,
  }) = _CommissionedNode;

  factory CommissionedNode.fromJson(Map<String, dynamic> json) =>
      _$CommissionedNodeFromJson(json);
}
