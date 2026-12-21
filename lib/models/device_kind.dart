import 'package:json_annotation/json_annotation.dart';

/// What a device is, chosen from its Matter device types.
@JsonEnum(fieldRename: FieldRename.snake)
enum DeviceKind {
  light,
  relay,
  cover,
  thermostat,
  fan,
  sensor,

  /// A value added to the server after this app was built.
  unknown,
}
