import 'package:json_annotation/json_annotation.dart';

/// What a device is within its [DeviceKind], for those that cover several
/// things.
@JsonEnum(fieldRename: FieldRename.snake)
enum DeviceSubtype {
  /// A relay that is plugged into a socket.
  plug,

  /// A relay that is wired in.
  mounted,

  /// A thermostat that is an air conditioner.
  airConditioner,
}
