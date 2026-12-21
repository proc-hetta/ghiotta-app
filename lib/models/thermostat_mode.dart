import 'package:json_annotation/json_annotation.dart';

/// Thermostat system mode.
@JsonEnum(fieldRename: FieldRename.snake)
enum ThermostatMode {
  off,
  auto,
  cool,
  heat,
  emergencyHeat,
  precooling,
  fanOnly,
  dry,
  sleep,
}
