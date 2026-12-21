import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:material_ui/material_ui.dart';

/// How a smart device is shown: what it is, and how it is doing. [on] replaces
/// the device's own state while it is being switched.
extension SmartDeviceDescription on DeviceState {
  /// Whether it can be switched, whatever its kind.
  bool get isSwitchable => on != null && can(.on) && can(.off);

  IconData icon({bool? on}) {
    final isOn = on ?? this.on ?? false;
    return switch (kind) {
      DeviceKind.light => isOn ? Icons.lightbulb : Icons.lightbulb_outline,
      DeviceKind.relay => switch (subtype) {
        DeviceSubtype.plug => isOn ? Icons.power : Icons.power_outlined,
        _ => isOn ? Icons.toggle_on : Icons.toggle_off_outlined,
      },
      DeviceKind.cover => position == 0 ? Icons.blinds_closed : Icons.blinds,
      DeviceKind.thermostat =>
        subtype == DeviceSubtype.airConditioner
            ? Icons.ac_unit
            : Icons.thermostat,
      DeviceKind.fan => Icons.air,
      DeviceKind.sensor => switch (this) {
        DeviceState(:final contact?) =>
          contact ? Icons.sensor_door : Icons.meeting_room_outlined,
        DeviceState(leak: _?) => Icons.water_damage_outlined,
        DeviceState(occupied: _?) => Icons.directions_walk,
        _ when has('temperature') => Icons.device_thermostat,
        _ when has('humidity') => Icons.water_drop_outlined,
        _ when has('illuminance') => Icons.light_mode_outlined,
        _ when has('pressure') => Icons.speed,
        _ => Icons.sensors,
      },
      DeviceKind.unknown => Icons.devices_other,
    };
  }

  /// What it is, in words.
  String kindName(Translations translations) {
    final t = translations.smartDevices.kinds;
    return switch (kind) {
      DeviceKind.light => t.light,
      DeviceKind.relay => subtype == DeviceSubtype.plug ? t.plug : t.relay,
      DeviceKind.cover => t.cover,
      DeviceKind.thermostat =>
        subtype == DeviceSubtype.airConditioner
            ? t.airConditioner
            : t.thermostat,
      DeviceKind.fan => t.fan,
      DeviceKind.sensor => switch (this) {
        DeviceState(contact: _?) => t.contact,
        DeviceState(leak: _?) => t.leak,
        DeviceState(occupied: _?) => t.occupancy,
        _ when has('temperature') => t.temperature,
        _ when has('humidity') => t.humidity,
        _ when has('illuminance') => t.illuminance,
        _ when has('pressure') => t.pressure,
        _ => t.sensor,
      },
      DeviceKind.unknown => t.unknown,
    };
  }

  /// Its name, or what it is until it has one.
  String displayName(Translations translations) =>
      name ?? '${kindName(translations)} $id';

  /// Its state in a few words, e.g. "On · 60%".
  String status(Translations translations, {bool? on}) {
    final t = translations.smartDevices;
    if (!online) return t.offline;
    final isOn = on ?? this.on;
    final readings = _readings(t);
    return [
      if (kind == DeviceKind.cover)
        switch (position) {
          _ when moving ?? false => t.moving,
          null => t.unknown,
          0 => t.closed,
          100 => t.open,
          final position => t.openPercent(percent: position),
        },
      if (isOn == false)
        t.off
      else ...[
        // The levels reported while switching are those of the fade.
        if (kind case DeviceKind.light || DeviceKind.relay) ...[
          if (isOn != null) t.on,
          if (on == null)
            if (brightness case final brightness?) t.percent(value: brightness),
          if (colorLoop ?? false) t.colorLoop,
        ],
        if (kind case DeviceKind.thermostat)
          switch ((mode, running)) {
            (ThermostatMode.off, _) => t.off,
            (_, ThermostatRunning.heating) => t.heating,
            (_, ThermostatRunning.cooling) => t.cooling,
            (_, ThermostatRunning.fan) => t.fanRunning,
            _ => t.idle,
          },
        if (kind case DeviceKind.fan)
          if (fanMode case final mode?) mode.label(translations),
      ],
      ...readings,
      if (kind == DeviceKind.sensor && readings.isEmpty) t.unknown,
      if (battery case final battery? when battery <= 20)
        t.lowBattery(percent: battery),
    ].join(' · ');
  }

  List<String> _readings(Translations$smartDevices$en t) => [
    if (contact case final contact?) contact ? t.closed : t.open,
    if (leak case final leak?) leak ? t.leak : t.dry,
    if (occupied case final occupied?) occupied ? t.motion : t.noMotion,
    if (temperature case final value?) t.temperature(value: _round(value)),
    if (humidity case final value?) t.humidity(value: value.round()),
    if (illuminance case final value?) t.illuminance(value: value.round()),
    if (pressure case final value?) t.pressure(value: value),
  ];

  static double _round(double value) => (value * 10).round() / 10;
}

String thermostatModeName(
  Translations$smartDevices$en t,
  ThermostatMode mode,
) => switch (mode) {
  .off => t.off,
  .auto => t.fanAuto,
  .cool => t.modeCool,
  .heat => t.modeHeat,
  .emergencyHeat => t.modeEmergencyHeat,
  .precooling => t.modePrecooling,
  .fanOnly => t.modeFanOnly,
  .dry => t.modeDry,
  .sleep => t.modeSleep,
};

extension FanModeLabel on FanMode {
  String label(Translations translations) {
    final t = translations.smartDevices;
    return switch (this) {
      .off => t.off,
      .low => t.fanLow,
      .medium => t.fanMedium,
      .high => t.fanHigh,
      .on => t.on,
      .auto => t.fanAuto,
      .smart => t.fanSmart,
    };
  }
}
