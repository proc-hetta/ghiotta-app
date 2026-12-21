import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/widgets/smart_device_controls/value_slider.dart';
import 'package:material_ui/material_ui.dart';

/// Opening, position and tilt.
class CoverControls extends StatelessWidget {
  final DeviceState device;
  final ValueChanged<DeviceAction> act;

  const CoverControls({super.key, required this.device, required this.act});

  @override
  Widget build(BuildContext context) {
    final t = context.t.smartDevices;
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        if (device.can(.open) || device.can(.stop) || device.can(.close))
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: .center,
              children: [
                for (final (kind, action, icon, label) in [
                  (
                    ActionKind.open,
                    const DeviceAction.open(),
                    Icons.keyboard_arrow_up,
                    t.openAction,
                  ),
                  (
                    ActionKind.stop,
                    const DeviceAction.stop(),
                    Icons.stop,
                    t.stopAction,
                  ),
                  (
                    ActionKind.close,
                    const DeviceAction.close(),
                    Icons.keyboard_arrow_down,
                    t.closeAction,
                  ),
                ])
                  if (device.can(kind))
                    FilledButton.tonalIcon(
                      onPressed: () => act(action),
                      icon: Icon(icon),
                      label: Text(label),
                    ),
              ],
            ),
          ),
        if (device.can(.setPosition))
          ValueSlider(
            icon: Icons.height,
            label: t.position,
            // Where it is going, or the slider would go back at first.
            value: (device.targetPosition ?? device.position)?.toDouble(),
            min: 0,
            max: 100,
            format: (value) => t.percent(value: value.round()),
            onChosen: (value) => act(.setPosition(position: value.round())),
          ),
        if (device.can(.setTilt))
          ValueSlider(
            icon: Icons.line_weight,
            label: t.tilt,
            value: device.tilt?.toDouble(),
            min: 0,
            max: 100,
            format: (value) => t.percent(value: value.round()),
            onChosen: (value) => act(.setTilt(tilt: value.round())),
          ),
      ],
    );
  }
}
