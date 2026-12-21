import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ghiotta_app/blocs/smart_devices.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/widgets/smart_device_controls/climate.dart';
import 'package:ghiotta_app/widgets/smart_device_controls/cover.dart';
import 'package:ghiotta_app/widgets/smart_device_controls/light.dart';
import 'package:ghiotta_app/widgets/smart_device_controls/other.dart';
import 'package:material_ui/material_ui.dart';

/// Whatever [device] can be asked to do, but for switching it. Each group only
/// shows what the device supports, and may be empty.
class SmartDeviceControls extends StatelessWidget {
  final DeviceState device;

  /// Whether to also show its settings.
  final bool isAdmin;

  const SmartDeviceControls({
    super.key,
    required this.device,
    required this.isAdmin,
  });

  @override
  Widget build(BuildContext context) {
    void act(DeviceAction action) => context.read<SmartDevicesBloc>().add(
      SmartDevicesEvent.actionRequested(device.id, action),
    );
    return IgnorePointer(
      ignoring: !device.online,
      child: Opacity(
        opacity: device.online ? 1 : 0.4,
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            LightControls(device: device, act: act),
            CoverControls(device: device, act: act),
            ClimateControls(device: device, act: act),
            OtherControls(device: device, isAdmin: isAdmin, act: act),
          ],
        ),
      ),
    );
  }
}
