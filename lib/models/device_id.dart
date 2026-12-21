import 'package:freezed_annotation/freezed_annotation.dart';

part 'device_id.freezed.dart';

/// A device: one endpoint of a Matter node. Serialized as `"node:endpoint"`,
/// e.g. `"5:1"`; [toString] gives the same form, so it can be used as a path
/// parameter.
@Freezed(fromJson: false, toJson: false)
abstract class DeviceId with _$DeviceId {
  const DeviceId._();

  const factory DeviceId({required int nodeId, required int endpointId}) =
      _DeviceId;

  /// Parses `"node:endpoint"`; throws a [FormatException] otherwise.
  factory DeviceId.parse(String value) {
    final parts = value.split(':');
    final nodeId = parts.length == 2 ? int.tryParse(parts[0]) : null;
    final endpointId = parts.length == 2 ? int.tryParse(parts[1]) : null;
    if (nodeId == null || endpointId == null) {
      throw FormatException(
        'Invalid device id, expected "node:endpoint"',
        value,
      );
    }
    return DeviceId(nodeId: nodeId, endpointId: endpointId);
  }

  factory DeviceId.fromJson(String json) => DeviceId.parse(json);

  String toJson() => '$nodeId:$endpointId';

  @override
  String toString() => toJson();
}
