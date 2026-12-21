import 'package:json_annotation/json_annotation.dart';

/// The actions a device supports, named like the `action` tag of [DeviceAction].
@JsonEnum(fieldRename: FieldRename.snake)
enum ActionKind {
  on,
  off,
  toggle,
  onFor,
  setPowerOnBehavior,
  setFade,
  setBrightness,
  setBrightnessOnly,
  setColorTemperature,
  setColorHs,
  setColorXy,
  setColorLoop,
  identify,
  triggerEffect,
  open,
  close,
  stop,
  setPosition,
  setTilt,
  setMode,
  setHeatingSetpoint,
  setCoolingSetpoint,
  setFanMode,
}
