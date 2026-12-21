import 'package:json_annotation/json_annotation.dart';

/// Why an action on a device failed.
@JsonEnum(fieldRename: FieldRename.snake)
enum DeviceErrorKind {
  notFound,
  offline,
  unsupported,
  invalidValue,
  busy,
  timeout,
  failed,

  /// A value added to the server after this app was built.
  unknown,
}
