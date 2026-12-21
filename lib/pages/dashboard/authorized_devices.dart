import 'package:auto_route/auto_route.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ghiotta_app/blocs/authorized_devices.dart';
import 'package:ghiotta_app/blocs/session.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/router.gr.dart';
import 'package:ghiotta_app/widgets/add_button.dart';
import 'package:ghiotta_app/widgets/authorized_device_sheet.dart';
import 'package:ghiotta_app/widgets/message.dart';
import 'package:material_ui/material_ui.dart';

@RoutePage()
class AuthorizedDevicesPage extends StatelessWidget {
  const AuthorizedDevicesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AuthorizedDevicesBloc>(
      create: (context) => AuthorizedDevicesBloc(apiRepo: context.read()),
      child: const _AuthorizedDevicesView(),
    );
  }
}

class _AuthorizedDevicesView extends StatefulWidget {
  const _AuthorizedDevicesView();

  @override
  State<_AuthorizedDevicesView> createState() => _AuthorizedDevicesViewState();
}

class _AuthorizedDevicesViewState extends State<_AuthorizedDevicesView> {
  // The bloc loads the devices when created, i.e. when the tab is first opened.
  bool _wasActive = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Tabs are kept alive: load again when coming back to this one.
    final isActive =
        context.watchTabsRouter.current.name == AuthorizedDevicesRoute.name;
    if (isActive && !_wasActive) {
      context.read<AuthorizedDevicesBloc>().add(
        const AuthorizedDevicesEvent.loadRequested(),
      );
    }
    _wasActive = isActive;
  }

  Future<void> _add() async {
    final bloc = context.read<AuthorizedDevicesBloc>();
    await context.pushRoute(const AddAuthorizedDeviceRoute());
    // Even when leaving early: the request may have reached the server.
    if (!bloc.isClosed) {
      bloc.add(const AuthorizedDevicesEvent.loadRequested());
    }
  }

  Future<void> _refresh() async {
    final bloc = context.read<AuthorizedDevicesBloc>()
      ..add(const AuthorizedDevicesEvent.loadRequested());
    await bloc.stream.firstWhere(
      (state) => !state.isLoading,
      orElse: () => bloc.state,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t.authorizedDevices;
    return Scaffold(
      appBar: AppBar(title: Text(context.t.dashboard.authorizedDevices)),
      floatingActionButton: AddButton(tooltip: t.add, onPressed: _add),
      body: BlocConsumer<AuthorizedDevicesBloc, AuthorizedDevicesState>(
        // Without devices to show, the error takes the whole page instead.
        listenWhen: (previous, current) =>
            current.devices != null &&
            current.loadError != null &&
            current.loadError != previous.loadError,
        listener: (context, state) => showMessage(context, t.loadFailed),
        builder: (context, state) => switch (state.devices) {
          final devices? => RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: AddButton.clearance,
              itemCount: devices.length,
              itemBuilder: (context, index) => _DeviceTile(devices[index]),
            ),
          ),
          null when state.loadError != null => Center(
            child: Column(
              mainAxisSize: .min,
              spacing: 16,
              children: [
                Text(t.loadFailed),
                FilledButton(onPressed: _refresh, child: Text(t.retry)),
              ],
            ),
          ),
          null => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}

class _DeviceTile extends StatelessWidget {
  final AuthorizedDevice device;

  const _DeviceTile(this.device);

  @override
  Widget build(BuildContext context) {
    final t = context.t.authorizedDevices;
    final isSelf = context.select<SessionBloc, bool>(
      (session) => switch (session.state) {
        SessionAuthenticated(device: final self) => self.id == device.id,
        _ => false,
      },
    );
    final details = [if (isSelf) t.thisDevice, if (!device.enabled) t.disabled];
    final color = device.enabled ? null : Theme.of(context).disabledColor;
    return ListTile(
      leading: Icon(
        device.enabled ? Icons.smartphone : Icons.phonelink_off,
        color: color,
      ),
      title: Text(device.name, style: TextStyle(color: color)),
      subtitle: details.isEmpty ? null : Text(details.join(' · ')),
      trailing: device.admin ? Chip(label: Text(t.admin)) : null,
      onTap: () =>
          showAuthorizedDeviceSheet(context, id: device.id, isSelf: isSelf),
    );
  }
}
