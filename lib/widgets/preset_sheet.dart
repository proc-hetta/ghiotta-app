import 'package:auto_route/auto_route.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ghiotta_app/blocs/presets.dart';
import 'package:ghiotta_app/blocs/session.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/router.gr.dart';
import 'package:ghiotta_app/widgets/closing.dart';
import 'package:ghiotta_app/widgets/confirm_dialog.dart';
import 'package:ghiotta_app/widgets/preset_description.dart';
import 'package:ghiotta_app/widgets/rename_dialog.dart';
import 'package:ghiotta_app/widgets/sheet_tiles.dart';
import 'package:ghiotta_app/widgets/smart_device_avatar.dart';
import 'package:ghiotta_app/widgets/smart_device_description.dart';
import 'package:material_ui/material_ui.dart';

/// Shows what the preset [id] holds, and what an admin can do with it.
Future<void> showPresetSheet(BuildContext context, {required int id}) {
  final bloc = context.read<PresetsBloc>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => BlocProvider.value(
      value: bloc,
      child: _PresetSheet(id: id),
    ),
  );
}

class _PresetSheet extends StatefulWidget {
  final int id;

  const _PresetSheet({required this.id});

  @override
  State<_PresetSheet> createState() => _PresetSheetState();
}

class _PresetSheetState extends State<_PresetSheet> {
  /// Only of what ended while open: the bloc's may be an old one.
  PresetOutcome? _outcome;

  Future<void> _rename(Preset preset) async {
    final bloc = context.read<PresetsBloc>();
    final name = await showRenameDialog(
      context,
      name: preset.name,
      hint: context.t.presets.nameHint,
      isValid: isValidPresetName,
    );
    if (name == null || !mounted) return;
    setState(() => _outcome = null);
    bloc.add(PresetsEvent.renameRequested(preset.id, name));
  }

  void _update(Preset preset) {
    final router = context.router;
    Navigator.pop(context);
    router.push(EditPresetRoute(preset: preset));
  }

  Future<void> _delete(Preset preset) async {
    final bloc = context.read<PresetsBloc>();
    final t = context.t.presets;
    final isConfirmed = await showConfirmDialog(
      context,
      title: t.deleteTitle(name: preset.name),
      message: t.deleteMessage,
      action: t.delete,
    );
    if (!isConfirmed || !mounted) return;
    setState(() => _outcome = null);
    bloc.add(PresetsEvent.deleteRequested(preset.id));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t.presets;
    final theme = Theme.of(context);
    final isAdmin = context.select<SessionBloc, bool>(
      (session) => session.state.isAdmin,
    );
    return MultiBlocListener(
      listeners: [
        AdminLossListener(),
        BlocListener<PresetsBloc, PresetsState>(
          listenWhen: (previous, current) =>
              current.outcome != null && previous.outcome != current.outcome,
          listener: (_, state) => setState(() => _outcome = state.outcome),
        ),
      ],
      child: BlocConsumer<PresetsBloc, PresetsState>(
        listenWhen: (previous, current) =>
            previous.find(widget.id) != null && current.find(widget.id) == null,
        // Deleted, maybe by someone else.
        listener: (context, _) => closeRoute(context),
        buildWhen: (_, current) => current.find(widget.id) != null,
        builder: (context, state) {
          final preset = state.find(widget.id);
          if (preset == null) return const SizedBox.shrink();
          return SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: .min,
                children: [
                  ListTile(
                    title: Text(preset.name, style: theme.textTheme.titleLarge),
                    subtitle: Text(t.contents),
                  ),
                  if (_outcome case final outcome?)
                    _OutcomeTile(outcome, state.devices),
                  for (final entry in preset.devices)
                    if (state.devices[entry.id] case final device?)
                      ListTile(
                        leading: SmartDeviceAvatar(
                          device: entry.applyTo(device),
                        ),
                        title: Text(device.displayName(context.t)),
                        subtitle: Text(entry.status(device, context.t)),
                      ),
                  if (isAdmin) ...[
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.edit_outlined),
                      title: Text(context.t.rename.title),
                      onTap: () => _rename(preset),
                    ),
                    ListTile(
                      leading: const Icon(Icons.save_as_outlined),
                      title: Text(t.update),
                      subtitle: Text(t.updateHint),
                      onTap: () => _update(preset),
                    ),
                    DeleteTile(title: t.delete, onTap: () => _delete(preset)),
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

class _OutcomeTile extends StatelessWidget {
  final PresetOutcome outcome;
  final Map<DeviceId, DeviceState> devices;

  const _OutcomeTile(this.outcome, this.devices);

  @override
  Widget build(BuildContext context) {
    final message = describePresetOutcome(context.t, outcome, devices);
    return switch (outcome) {
      PresetApplied(failed: []) => ListTile(
        leading: const Icon(Icons.check),
        title: Text(message),
      ),
      _ => ErrorTile(message),
    };
  }
}
