import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/widgets/smart_device_controls/choices.dart';
import 'package:material_ui/material_ui.dart';

/// What has nothing to do with the kind of device.
class OtherControls extends StatelessWidget {
  final DeviceState device;

  /// Whether to also show its settings.
  final bool isAdmin;
  final ValueChanged<DeviceAction> act;

  const OtherControls({
    super.key,
    required this.device,
    required this.isAdmin,
    required this.act,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.t.smartDevices;
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        if (device.can(.onFor))
          Choices(
            label: t.onFor,
            children: [
              for (final minutes in const [5, 15, 30, 60])
                ActionChip(
                  label: Text(t.minutes(value: minutes)),
                  onPressed: () => act(.onFor(seconds: minutes * 60)),
                ),
            ],
          ),
        if (isAdmin && device.can(.setPowerOnBehavior))
          Choices(
            label: t.powerOn,
            children: [
              for (final (behavior, label) in [
                (PowerOnBehavior.previous, t.powerOnPrevious),
                (PowerOnBehavior.on, t.on),
                (PowerOnBehavior.off, t.off),
                // Of little use, but may have been set elsewhere.
                if (device.powerOnBehavior == .toggle)
                  (PowerOnBehavior.toggle, t.powerOnToggle),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: device.powerOnBehavior == behavior,
                  onSelected: (_) =>
                      act(.setPowerOnBehavior(powerOnBehavior: behavior)),
                ),
            ],
          ),
        if (device.can(.identify))
          ListTile(
            leading: const Icon(Icons.location_searching),
            title: Text(t.identify),
            subtitle: Text(t.identifyHint),
            onTap: () => act(const .identify(seconds: 10)),
          ),
      ],
    );
  }
}
