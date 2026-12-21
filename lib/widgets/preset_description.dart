import 'package:dio/dio.dart';
import 'package:ghiotta_app/blocs/presets.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/widgets/light_color.dart';
import 'package:ghiotta_app/widgets/smart_device_description.dart';
import 'package:material_ui/material_ui.dart';

extension PresetEntryDescription on PresetEntry {
  /// [device] as the preset leaves it.
  DeviceState applyTo(DeviceState device) => DeviceState(
    id: id,
    name: device.name,
    kind: device.kind,
    subtype: device.subtype,
    online: true,
    on: state.on,
    brightness: state.brightness,
    color: switch (state.color) {
      PresetColorHs(:final hue, :final saturation) => DeviceColor.hs(
        hue: hue,
        saturation: saturation,
      ),
      PresetColorXy(:final x, :final y) => DeviceColor.xy(x: x, y: y),
      PresetColorTemperature() => const DeviceColor.temperature(),
      PresetColorUnknown() => const DeviceColor.unknown(),
      null => null,
    },
    colorTemperature: switch (state.color) {
      PresetColorTemperature(:final kelvin) => ColorTemperature(
        kelvin: kelvin,
        minKelvin: kelvin,
        maxKelvin: kelvin,
      ),
      _ => null,
    },
    position: state.position,
    tilt: state.tilt,
    mode: state.mode,
    fanMode: state.fanMode,
  );

  /// What it saves of [device], in a few words.
  String status(DeviceState device, Translations translations) {
    final t = translations.smartDevices;
    // What it was doing isn't saved, only what it was set to.
    if (device.kind != DeviceKind.thermostat || state.on == false) {
      return applyTo(device).status(translations);
    }
    return [
      if (state.mode case final mode?) thermostatModeName(t, mode),
      if (state.mode case .heat || .auto || .emergencyHeat)
        if (state.heatingSetpoint case final celsius?)
          t.temperature(value: celsius),
      if (state.mode case .cool || .auto || .precooling)
        if (state.coolingSetpoint case final celsius?)
          t.temperature(value: celsius),
    ].join(' · ');
  }
}

/// How an action on a preset went, in words.
String describePresetOutcome(
  Translations translations,
  PresetOutcome outcome,
  Map<DeviceId, DeviceState> devices,
) {
  final t = translations.presets;
  final name = outcome.preset.name;
  return switch (outcome) {
    PresetApplied(failed: []) => t.applied(name: name),
    PresetApplied(:final failed) => t.appliedPartly(
      name: name,
      devices: [
        for (final id in failed)
          devices[id]?.displayName(translations) ?? '$id',
      ].join(', '),
    ),
    PresetFailed(error: DioException(response: Response(statusCode: 409))) =>
      t.nameTaken,
    PresetFailed() => t.actionFailed,
  };
}

/// A preset by the colours of its lights.
class PresetAvatar extends StatelessWidget {
  final Preset preset;
  final Map<DeviceId, DeviceState> devices;
  final bool isApplying;

  const PresetAvatar({
    super.key,
    required this.preset,
    required this.devices,
    this.isApplying = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = {
      for (final entry in preset.devices)
        if ((entry.state.on, devices[entry.id]) case (true, final device?))
          ?entry.applyTo(device).lightColor,
    }.toList();
    return SizedBox.square(
      dimension: 40,
      child: Stack(
        fit: .expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: .circle,
              color: switch (colors) {
                [] => scheme.primaryContainer,
                [final color] => color,
                _ => null,
              },
              gradient: colors.length > 1
                  ? LinearGradient(colors: colors)
                  : null,
              border: colors.isEmpty
                  ? null
                  : Border.all(color: scheme.outlineVariant),
            ),
            child: colors.isEmpty
                ? Icon(Icons.palette_outlined, color: scheme.onPrimaryContainer)
                : null,
          ),
          if (isApplying) const CircularProgressIndicator(),
        ],
      ),
    );
  }
}
