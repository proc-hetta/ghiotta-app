import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/widgets/smart_device_controls/choices.dart';
import 'package:ghiotta_app/widgets/smart_device_controls/value_slider.dart';
import 'package:ghiotta_app/widgets/smart_device_description.dart';
import 'package:material_ui/material_ui.dart';

/// Thermostats, air conditioners and fans.
class ClimateControls extends StatelessWidget {
  final DeviceState device;
  final ValueChanged<DeviceAction> act;

  const ClimateControls({super.key, required this.device, required this.act});

  @override
  Widget build(BuildContext context) {
    final t = context.t.smartDevices;
    final modes = device.modes ?? const [];
    final fanModes = device.fanModes ?? const [];
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        if (device.can(.setMode) && modes.isNotEmpty)
          Choices(
            label: t.mode,
            children: [
              for (final mode in modes)
                ChoiceChip(
                  label: Text(thermostatModeName(t, mode)),
                  selected: device.mode == mode,
                  onSelected: (_) => act(.setMode(mode: mode)),
                ),
            ],
          ),
        if (device.heatingSetpoint case final setpoint?
            when device.can(.setHeatingSetpoint))
          ValueSlider(
            icon: Icons.local_fire_department_outlined,
            label: t.heatTo,
            value: setpoint.celsius,
            min: setpoint.min,
            max: setpoint.max,
            step: 0.5,
            tolerance: 0.1,
            format: (value) => t.temperature(value: value),
            onChosen: (value) => act(.setHeatingSetpoint(celsius: value)),
          ),
        if (device.coolingSetpoint case final setpoint?
            when device.can(.setCoolingSetpoint))
          ValueSlider(
            icon: Icons.ac_unit,
            label: t.coolTo,
            value: setpoint.celsius,
            min: setpoint.min,
            max: setpoint.max,
            step: 0.5,
            tolerance: 0.1,
            format: (value) => t.temperature(value: value),
            onChosen: (value) => act(.setCoolingSetpoint(celsius: value)),
          ),
        if (device.can(.setFanMode) && fanModes.isNotEmpty)
          Choices(
            label: t.fanSpeed,
            children: [
              for (final mode in fanModes)
                ChoiceChip(
                  label: Text(mode.label(context.t)),
                  selected: device.fanMode == mode,
                  onSelected: (_) => act(.setFanMode(fanMode: mode)),
                ),
            ],
          ),
      ],
    );
  }
}
