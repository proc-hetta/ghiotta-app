import 'package:freezed_annotation/freezed_annotation.dart';

part 'setpoint.freezed.dart';
part 'setpoint.g.dart';

/// A thermostat setpoint and its allowed range, in °C.
@freezed
abstract class Setpoint with _$Setpoint {
  const factory Setpoint({
    required double celsius,
    required double min,
    required double max,
  }) = _Setpoint;

  factory Setpoint.fromJson(Map<String, dynamic> json) =>
      _$SetpointFromJson(json);
}
