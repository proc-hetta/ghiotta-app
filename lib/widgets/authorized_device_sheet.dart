import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ghiotta_app/blocs/authorized_devices.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/widgets/closing.dart';
import 'package:ghiotta_app/widgets/confirm_dialog.dart';
import 'package:ghiotta_app/widgets/rename_dialog.dart';
import 'package:ghiotta_app/widgets/sheet_tiles.dart';
import 'package:material_ui/material_ui.dart';

/// Shows what an admin can do with the authorized device [id]. [isSelf] tells
/// whether it is the one in use, which can lock itself out.
Future<void> showAuthorizedDeviceSheet(
  BuildContext context, {
  required int id,
  required bool isSelf,
}) async {
  final bloc = context.read<AuthorizedDevicesBloc>();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => BlocProvider.value(
      value: bloc,
      child: _AuthorizedDeviceSheet(id: id, isSelf: isSelf),
    ),
  );
  if (!bloc.isClosed) {
    bloc.add(const AuthorizedDevicesEvent.actionErrorDismissed());
  }
}

AuthorizedDevice? _find(AuthorizedDevicesState state, int id) =>
    state.devices?.where((device) => device.id == id).firstOrNull;

class _AuthorizedDeviceSheet extends StatelessWidget {
  final int id;
  final bool isSelf;

  const _AuthorizedDeviceSheet({required this.id, required this.isSelf});

  Future<void> _change(
    BuildContext context,
    PatchAuthorizedDevice patch,
  ) async {
    final bloc = context.read<AuthorizedDevicesBloc>();
    final t = context.t.authorizedDevices;
    final locksOut = patch.admin == false || patch.enabled == false;
    if (isSelf && locksOut) {
      final isConfirmed = await showConfirmDialog(
        context,
        title: t.selfTitle,
        message: patch.enabled == false ? t.selfDisable : t.selfDemote,
        action: t.proceed,
      );
      if (!isConfirmed) return;
    }
    if (!bloc.isClosed) {
      bloc.add(AuthorizedDevicesEvent.changeRequested(id, patch));
    }
  }

  Future<void> _rename(BuildContext context, AuthorizedDevice device) async {
    final name = await showRenameDialog(
      context,
      name: device.name,
      hint: context.t.authorizedDevices.nameHint,
      isValid: isValidAuthorizedDeviceName,
    );
    if (name == null || !context.mounted) return;
    await _change(context, PatchAuthorizedDevice(name: name));
  }

  Future<void> _delete(BuildContext context, AuthorizedDevice device) async {
    final bloc = context.read<AuthorizedDevicesBloc>();
    final t = context.t.authorizedDevices;
    final isConfirmed = await showConfirmDialog(
      context,
      title: t.deleteTitle(name: device.name),
      message: isSelf ? t.selfDelete : t.deleteMessage,
      action: t.delete,
    );
    if (isConfirmed && !bloc.isClosed) {
      bloc.add(AuthorizedDevicesEvent.deleteRequested(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t.authorizedDevices;
    final theme = Theme.of(context);
    return AdminLossListener(
      child: BlocConsumer<AuthorizedDevicesBloc, AuthorizedDevicesState>(
        listenWhen: (previous, current) =>
            _find(previous, id) != null && _find(current, id) == null,
        // Deleted, maybe by another admin.
        listener: (context, state) => closeRoute(context),
        buildWhen: (_, current) => _find(current, id) != null,
        builder: (context, state) {
          final device = _find(state, id);
          if (device == null) return const SizedBox.shrink();
          final isIdle = !state.isSaving;
          return SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: .min,
                children: [
                  ListTile(
                    title: Text(device.name, style: theme.textTheme.titleLarge),
                    subtitle: isSelf ? Text(t.thisDevice) : null,
                    trailing: IconButton(
                      icon: const Icon(Icons.edit_outlined),
                      tooltip: context.t.rename.title,
                      onPressed: isIdle ? () => _rename(context, device) : null,
                    ),
                  ),
                  if (state.actionError case final error?)
                    ErrorTile(_describe(context, error)),
                  SwitchListTile(
                    secondary: const Icon(Icons.check_circle_outline),
                    title: Text(t.enabled),
                    subtitle: Text(t.enabledHint),
                    value: device.enabled,
                    onChanged: isIdle
                        ? (value) => _change(
                            context,
                            PatchAuthorizedDevice(enabled: value),
                          )
                        : null,
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.admin_panel_settings_outlined),
                    title: Text(t.admin),
                    subtitle: Text(t.adminHint),
                    value: device.admin,
                    onChanged: isIdle
                        ? (value) => _change(
                            context,
                            PatchAuthorizedDevice(admin: value),
                          )
                        : null,
                  ),
                  DeleteTile(
                    title: t.delete,
                    enabled: isIdle,
                    onTap: () => _delete(context, device),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

String _describe(BuildContext context, Object error) {
  final t = context.t.authorizedDevices;
  return switch (error) {
    DioException(response: Response(statusCode: 409)) => t.nameTaken,
    // The name's length is checked before sending it.
    DioException(response: Response(statusCode: 422)) => t.lastAdmin,
    _ => t.actionFailed,
  };
}
