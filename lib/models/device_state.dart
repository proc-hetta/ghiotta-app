import 'package:freezed_annotation/freezed_annotation.dart';

import 'action_kind.dart';
import 'color_temperature.dart';
import 'device_color.dart';
import 'device_id.dart';
import 'device_kind.dart';
import 'device_subtype.dart';
import 'fan_mode.dart';
import 'known_enum_values.dart';
import 'power_on_behavior.dart';
import 'setpoint.dart';
import 'thermostat_mode.dart';
import 'thermostat_running.dart';

part 'device_state.freezed.dart';
part 'device_state.g.dart';

/// The current state of a device.
///
/// Fields the device doesn't have are absent from the JSON. Some fields
/// ([powerOnBehavior], [brightness], [temperature], [humidity], [pressure],
/// [illuminance], [battery], [position], [targetPosition], [tilt]) are also
/// `null` when the device has them but their value is unknown: use [has] to
/// tell the two apart.
@freezed
abstract class DeviceState with _$DeviceState {
  const DeviceState._();

  const factory DeviceState({
    required DeviceId id,

    /// Null until the device is named.
    String? name,
    @JsonKey(unknownEnumValue: DeviceKind.unknown) required DeviceKind kind,

    /// Null when [kind] says it all, or the difference can't be known: older
    /// plugs and wired relays look the same.
    @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
    DeviceSubtype? subtype,
    required bool online,
    bool? on,
    @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
    PowerOnBehavior? powerOnBehavior,

    /// How long switching on and off takes to fade, for devices that let it be
    /// set. Others may still fade in their own time.
    double? fadeSeconds,

    /// 1–100.
    int? brightness,
    ColorTemperature? colorTemperature,
    DeviceColor? color,

    /// Whether the light is cycling through the hues, with [color] following.
    /// Null for lights that can't.
    bool? colorLoop,

    /// °C.
    double? temperature,

    /// %.
    double? humidity,

    /// hPa.
    int? pressure,

    /// lux.
    double? illuminance,
    bool? occupied,

    /// True when closed.
    bool? contact,

    /// True when water is detected.
    bool? leak,

    /// 0–100 %.
    int? battery,

    /// 0–100 % open.
    int? position,

    /// 0–100 % open.
    int? targetPosition,

    /// 0–100 % open.
    int? tilt,
    bool? moving,
    @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
    ThermostatMode? mode,
    @JsonKey(fromJson: _knownThermostatModes) List<ThermostatMode>? modes,
    Setpoint? heatingSetpoint,
    Setpoint? coolingSetpoint,
    @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
    ThermostatRunning? running,
    @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
    FanMode? fanMode,
    @JsonKey(fromJson: _knownFanModes) List<FanMode>? fanModes,

    /// The actions [DeviceAction] the device supports.
    @JsonKey(fromJson: _knownActionKinds)
    @Default(<ActionKind>[])
    List<ActionKind> actions,

    /// The JSON keys the server sent, see [has].
    @JsonKey(readValue: _readKeys, includeToJson: false)
    @Default(<String>{})
    Set<String> fields,
  }) = _DeviceState;

  factory DeviceState.fromJson(Map<String, dynamic> json) =>
      _$DeviceStateFromJson(json);

  /// Whether the device has the field with this JSON [key] (snake_case),
  /// even when its value is unknown (`null`).
  bool has(String key) => fields.contains(key);

  /// Whether the device supports [action].
  bool can(ActionKind action) => actions.contains(action);
}

/// By name, those without one last.
int compareDevices(DeviceState a, DeviceState b) {
  final order = switch ((a.name, b.name)) {
    (final a?, final b?) => a.toLowerCase().compareTo(b.toLowerCase()),
    (null, null) => 0,
    (null, _) => 1,
    (_, null) => -1,
  };
  if (order != 0) return order;
  final byNode = a.id.nodeId.compareTo(b.id.nodeId);
  return byNode != 0 ? byNode : a.id.endpointId.compareTo(b.id.endpointId);
}

List<ThermostatMode> _knownThermostatModes(List<dynamic> json) =>
    knownEnumValues(_$ThermostatModeEnumMap, json);

List<FanMode> _knownFanModes(List<dynamic> json) =>
    knownEnumValues(_$FanModeEnumMap, json);

List<ActionKind> _knownActionKinds(List<dynamic> json) =>
    knownEnumValues(_$ActionKindEnumMap, json);

Object? _readKeys(Map<dynamic, dynamic> json, String _) => json.keys.toList();
