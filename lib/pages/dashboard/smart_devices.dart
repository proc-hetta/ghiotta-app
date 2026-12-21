import 'package:auto_route/auto_route.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ghiotta_app/blocs/session.dart';
import 'package:ghiotta_app/blocs/smart_devices.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/router.gr.dart';
import 'package:ghiotta_app/widgets/add_button.dart';
import 'package:ghiotta_app/widgets/feed_list.dart';
import 'package:ghiotta_app/widgets/message.dart';
import 'package:ghiotta_app/widgets/smart_device_avatar.dart';
import 'package:ghiotta_app/widgets/smart_device_description.dart';
import 'package:ghiotta_app/widgets/smart_device_sheet.dart';
import 'package:material_ui/material_ui.dart';

@RoutePage()
class SmartDevicesPage extends StatelessWidget {
  const SmartDevicesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SmartDevicesBloc>(
      create: (context) => SmartDevicesBloc(
        apiRepo: context.read(),
        devicesRepo: context.read(),
      ),
      child: const _SmartDevicesView(),
    );
  }
}

class _SmartDevicesView extends StatelessWidget {
  const _SmartDevicesView();

  void _showFailure(BuildContext context, SmartDeviceFailure failure) {
    // The sheet, which would cover it, shows it instead.
    if (!ModalRoute.of(context)!.isCurrent) return;
    showMessage(context, describeSmartDeviceFailure(context.t, failure));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t.smartDevices;
    final isAdmin = context.select<SessionBloc, bool>(
      (session) => session.state.isAdmin,
    );
    return Scaffold(
      appBar: AppBar(title: Text(context.t.dashboard.smartDevices)),
      floatingActionButton: isAdmin
          ? AddButton(
              tooltip: t.add,
              onPressed: () => context.pushRoute(const AddSmartDeviceRoute()),
            )
          : null,
      body: BlocConsumer<SmartDevicesBloc, SmartDevicesState>(
        listenWhen: (previous, current) =>
            current.failure != null && previous.failure != current.failure,
        listener: (context, state) => _showFailure(context, state.failure!),
        builder: (context, state) => FeedList(
          items: state.devices,
          isInterrupted: state.isInterrupted,
          isMatterConnected: state.isMatterConnected,
          loadFailed: t.loadFailed,
          empty: t.empty,
          buildItem: (device) => _DeviceTile(
            key: ValueKey(device.id),
            device: device,
            switchingTo: state.switching[device.id],
          ),
        ),
      ),
    );
  }
}

class _DeviceTile extends StatelessWidget {
  final DeviceState device;
  final bool? switchingTo;

  const _DeviceTile({
    super.key,
    required this.device,
    required this.switchingTo,
  });

  @override
  Widget build(BuildContext context) {
    final color = device.online ? null : Theme.of(context).disabledColor;
    return ListTile(
      leading: SmartDeviceAvatar(device: device, switchingTo: switchingTo),
      title: Text(
        device.displayName(context.t),
        maxLines: 2,
        overflow: .ellipsis,
        style: TextStyle(color: color),
      ),
      subtitle: Text(
        device.status(context.t, on: switchingTo),
        style: TextStyle(color: color),
      ),
      trailing: device.isSwitchable
          ? Switch(
              value: switchingTo ?? device.on ?? false,
              onChanged: device.online
                  ? (value) => context.read<SmartDevicesBloc>().add(
                      SmartDevicesEvent.switchRequested(device.id, value),
                    )
                  : null,
            )
          : null,
      onTap: () => showSmartDeviceSheet(context, id: device.id),
    );
  }
}
