import 'package:json_annotation/json_annotation.dart';

/// What a thermostat is doing right now.
@JsonEnum(fieldRename: FieldRename.snake)
enum ThermostatRunning { idle, heating, cooling, fan }
