import 'package:freezed_annotation/freezed_annotation.dart';

import 'fan_mode.dart';
import 'identify_effect.dart';
import 'power_on_behavior.dart';
import 'thermostat_mode.dart';

part 'device_action.freezed.dart';
part 'device_action.g.dart';

/// Body of `POST /devices/{id}/actions`, tagged by `action`. Which actions a
/// device supports is in [DeviceState.actions].
@Freezed(unionKey: 'action', unionValueCase: FreezedUnionCase.snake)
sealed class DeviceAction with _$DeviceAction {
  const factory DeviceAction.on() = OnAction;

  const factory DeviceAction.off() = OffAction;

  const factory DeviceAction.toggle() = ToggleAction;

  /// [seconds] 1–6553.
  const factory DeviceAction.onFor({required int seconds}) = OnForAction;

  const factory DeviceAction.setPowerOnBehavior({
    required PowerOnBehavior powerOnBehavior,
  }) = SetPowerOnBehaviorAction;

  /// How long switching on and off takes to fade: [seconds] 0–6553.4.
  const factory DeviceAction.setFade({required double seconds}) = SetFadeAction;

  /// [brightness] 1–100; turns the device on.
  const factory DeviceAction.setBrightness({required int brightness}) =
      SetBrightnessAction;

  /// [brightness] 1–100; leaves on/off as is.
  const factory DeviceAction.setBrightnessOnly({required int brightness}) =
      SetBrightnessOnlyAction;

  const factory DeviceAction.setColorTemperature({required int kelvin}) =
      SetColorTemperatureAction;

  /// [hue] 0–360, [saturation] 0–100.
  const factory DeviceAction.setColorHs({
    required int hue,
    required int saturation,
  }) = SetColorHsAction;

  /// CIE 1931 coordinates, 0–1.
  const factory DeviceAction.setColorXy({
    required double x,
    required double y,
  }) = SetColorXyAction;

  /// Cycles through the hues until stopped or another colour is set.
  const factory DeviceAction.setColorLoop({required bool active}) =
      SetColorLoopAction;

  const factory DeviceAction.identify({required int seconds}) = IdentifyAction;

  const factory DeviceAction.triggerEffect({required IdentifyEffect effect}) =
      TriggerEffectAction;

  const factory DeviceAction.open() = OpenAction;

  const factory DeviceAction.close() = CloseAction;

  const factory DeviceAction.stop() = StopAction;

  /// [position] 0–100 % open.
  const factory DeviceAction.setPosition({required int position}) =
      SetPositionAction;

  /// [tilt] 0–100 % open.
  const factory DeviceAction.setTilt({required int tilt}) = SetTiltAction;

  const factory DeviceAction.setMode({required ThermostatMode mode}) =
      SetModeAction;

  const factory DeviceAction.setHeatingSetpoint({required double celsius}) =
      SetHeatingSetpointAction;

  const factory DeviceAction.setCoolingSetpoint({required double celsius}) =
      SetCoolingSetpointAction;

  const factory DeviceAction.setFanMode({required FanMode fanMode}) =
      SetFanModeAction;

  factory DeviceAction.fromJson(Map<String, dynamic> json) =>
      _$DeviceActionFromJson(json);
}
