import 'package:freezed_annotation/freezed_annotation.dart';

import 'fan_mode.dart';
import 'preset_color.dart';
import 'thermostat_mode.dart';

part 'preset_state.freezed.dart';
part 'preset_state.g.dart';

/// The state a preset restores on one device. Only the fields that apply to the device are set.
@freezed
abstract class PresetState with _$PresetState {
  const factory PresetState({
    bool? on,

    /// 1–100.
    int? brightness,
    PresetColor? color,

    /// 0–100 % open.
    int? position,

    /// 0–100 % open.
    int? tilt,
    @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
    ThermostatMode? mode,

    /// °C.
    double? heatingSetpoint,

    /// °C.
    double? coolingSetpoint,
    @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
    FanMode? fanMode,
  }) = _PresetState;

  factory PresetState.fromJson(Map<String, dynamic> json) =>
      _$PresetStateFromJson(json);
}
