import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ghiotta_app/blocs/session.dart';
import 'package:ghiotta_app/blocs/smart_devices.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/widgets/closing.dart';
import 'package:ghiotta_app/widgets/confirm_dialog.dart';
import 'package:ghiotta_app/widgets/rename_dialog.dart';
import 'package:ghiotta_app/widgets/sheet_tiles.dart';
import 'package:ghiotta_app/widgets/smart_device_avatar.dart';
import 'package:ghiotta_app/widgets/smart_device_controls.dart';
import 'package:ghiotta_app/widgets/smart_device_description.dart';
import 'package:material_ui/material_ui.dart';

/// Shows the smart device [id] and what can be done with it.
Future<void> showSmartDeviceSheet(
  BuildContext context, {
  required DeviceId id,
}) {
  final bloc = context.read<SmartDevicesBloc>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => BlocProvider.value(
      value: bloc,
      child: _SmartDeviceSheet(id: id),
    ),
  );
}

/// Why an action failed, in words.
String describeSmartDeviceFailure(
  Translations translations,
  SmartDeviceFailure failure,
) {
  final t = translations.smartDevices;
  final name = failure.device.displayName(translations);
  return switch (failure) {
    // The Matter server goes on without the device.
    SmartDeviceRemovalFailed(
      error: DioException(response: Response(statusCode: 504)),
    ) =>
      t.removeSlow(name: name),
    SmartDeviceRemovalFailed() => t.removeFailed(name: name),
    SmartDeviceActionFailed(
      error: DioException(response: Response(statusCode: 409)),
    ) =>
      t.nameTaken,
    SmartDeviceActionFailed() => t.actionFailed(name: name),
  };
}

class _SmartDeviceSheet extends StatefulWidget {
  final DeviceId id;

  const _SmartDeviceSheet({required this.id});

  @override
  State<_SmartDeviceSheet> createState() => _SmartDeviceSheetState();
}

class _SmartDeviceSheetState extends State<_SmartDeviceSheet> {
  /// Only of what failed while open: the bloc's may be an old one.
  SmartDeviceFailure? _failure;
  SmartDeviceTimer? _timer;

  Future<void> _rename(DeviceState device) async {
    final bloc = context.read<SmartDevicesBloc>();
    final name = await showRenameDialog(
      context,
      name: device.name ?? '',
      hint: context.t.smartDevices.nameHint,
      isValid: isValidDeviceName,
    );
    if (name == null || !mounted) return;
    setState(() => _failure = null);
    bloc.add(SmartDevicesEvent.renameRequested(device.id, name));
  }

  Future<void> _remove(DeviceState device) async {
    final t = context.t.smartDevices;
    final bloc = context.read<SmartDevicesBloc>();
    final others = [
      for (final other in bloc.state.devices ?? const <DeviceState>[])
        if (other.id.nodeId == device.id.nodeId && other.id != device.id)
          other.displayName(context.t),
    ];
    final isConfirmed = await showConfirmDialog(
      context,
      title: t.removeTitle(name: device.displayName(context.t)),
      message: [
        if (others.isNotEmpty) t.removeOthers(devices: others.join(', ')),
        t.removeMessage,
        if (!device.online) t.removeOffline,
      ].join('\n\n'),
      action: t.remove,
    );
    if (!isConfirmed || !mounted) return;
    setState(() => _failure = null);
    bloc.add(SmartDevicesEvent.removeRequested(device.id));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isAdmin = context.select<SessionBloc, bool>(
      (session) => session.state.isAdmin,
    );
    return MultiBlocListener(
      listeners: [
        AdminLossListener(),
        BlocListener<SmartDevicesBloc, SmartDevicesState>(
          listenWhen: (previous, current) =>
              current.failure != null && previous.failure != current.failure,
          listener: (_, state) => setState(() => _failure = state.failure),
        ),
        BlocListener<SmartDevicesBloc, SmartDevicesState>(
          listenWhen: (previous, current) =>
              previous.timer != current.timer && current.timer?.id == widget.id,
          listener: (_, state) => setState(() => _timer = state.timer),
        ),
        BlocListener<SmartDevicesBloc, SmartDevicesState>(
          // Switching off ends it.
          listenWhen: (previous, current) =>
              previous.find(widget.id)?.on == true &&
              current.find(widget.id)?.on == false,
          listener: (_, _) => setState(() => _timer = null),
        ),
      ],
      child: BlocConsumer<SmartDevicesBloc, SmartDevicesState>(
        listenWhen: (previous, current) =>
            previous.find(widget.id) != null && current.find(widget.id) == null,
        // Removed, maybe by someone else.
        listener: (context, _) => closeRoute(context),
        buildWhen: (_, current) => current.find(widget.id) != null,
        builder: (context, state) {
          final device = state.find(widget.id);
          if (device == null) return const SizedBox.shrink();
          final switchingTo = state.switching[widget.id];
          final isRemoving = state.removing.contains(device.id.nodeId);
          final status = device.status(context.t, on: switchingTo);
          return SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: .min,
                children: [
                  ListTile(
                    leading: SmartDeviceAvatar(
                      device: device,
                      switchingTo: switchingTo,
                    ),
                    title: Text(
                      device.displayName(context.t),
                      style: theme.textTheme.titleLarge,
                    ),
                    subtitle: Text(
                      [
                        device.kindName(context.t),
                        if (status.isNotEmpty) status,
                      ].join(' · '),
                    ),
                    trailing: device.isSwitchable
                        ? Switch(
                            value: switchingTo ?? device.on ?? false,
                            onChanged: device.online
                                ? (value) =>
                                      context.read<SmartDevicesBloc>().add(
                                        SmartDevicesEvent.switchRequested(
                                          device.id,
                                          value,
                                        ),
                                      )
                                : null,
                          )
                        : null,
                  ),
                  if (_failure case final failure?)
                    ErrorTile(describeSmartDeviceFailure(context.t, failure)),
                  if (_timer case final timer?)
                    ListTile(
                      leading: const Icon(Icons.timer_outlined),
                      title: Text(
                        context.t.smartDevices.timerSet(
                          minutes: timer.seconds ~/ 60,
                        ),
                      ),
                    ),
                  SmartDeviceControls(device: device, isAdmin: isAdmin),
                  if (isAdmin) ...[
                    ListTile(
                      leading: const Icon(Icons.edit_outlined),
                      title: Text(context.t.rename.title),
                      onTap: () => _rename(device),
                    ),
                    DeleteTile(
                      title: context.t.smartDevices.remove,
                      isDeleting: isRemoving,
                      onTap: () => _remove(device),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
