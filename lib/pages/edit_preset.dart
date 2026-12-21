import 'package:auto_route/auto_route.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ghiotta_app/blocs/edit_preset.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/widgets/closing.dart';
import 'package:ghiotta_app/widgets/smart_device_avatar.dart';
import 'package:ghiotta_app/widgets/smart_device_description.dart';
import 'package:material_ui/material_ui.dart';

/// Saves a new preset, or the current states in [preset].
@RoutePage()
class EditPresetPage extends StatelessWidget {
  final Preset? preset;

  const EditPresetPage({super.key, this.preset});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<EditPresetBloc>(
      create: (context) => EditPresetBloc(
        apiRepo: context.read(),
        devicesRepo: context.read(),
        preset: preset,
      ),
      child: MultiBlocListener(
        listeners: [
          BlocListener<EditPresetBloc, EditPresetState>(
            listenWhen: (previous, current) =>
                current.isSaved && !previous.isSaved,
            listener: (context, _) => closeRoute(context),
          ),
          AdminLossListener(),
        ],
        child: _EditPresetView(preset),
      ),
    );
  }
}

class _EditPresetView extends StatefulWidget {
  final Preset? preset;

  const _EditPresetView(this.preset);

  @override
  State<_EditPresetView> createState() => _EditPresetViewState();
}

class _EditPresetViewState extends State<_EditPresetView> {
  late final _nameController = TextEditingController(text: widget.preset?.name);
  late final Set<DeviceId> _chosen = {
    for (final entry in widget.preset?.devices ?? const <PresetEntry>[])
      entry.id,
  };

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t.presets;
    final theme = Theme.of(context);
    final state = context.watch<EditPresetBloc>().state;
    final devices = state.devices ?? const [];
    final chosen = devices.where((d) => _chosen.contains(d.id)).toList();
    final name = _nameController.text.trim();
    final canSave = chosen.every((device) => device.canBeSaved);
    final isValid = isValidPresetName(name) && chosen.isNotEmpty && canSave;
    final problem = switch (state.error) {
      final error? => _describe(t, error),
      null when !canSave => t.unsavableChosen,
      null => null,
    };
    return Scaffold(
      appBar: AppBar(title: Text(widget.preset == null ? t.add : t.update)),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: _nameController,
                    enabled: !state.isSaving,
                    textCapitalization: .sentences,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: context.t.rename.name,
                      helperText: t.nameHint,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(t.saveHint, style: theme.textTheme.bodyMedium),
                ),
                if (state.devices == null)
                  const Center(child: CircularProgressIndicator())
                else if (devices.isEmpty)
                  Center(child: Text(t.noDevices)),
                for (final device in devices)
                  CheckboxListTile(
                    key: ValueKey(device.id),
                    secondary: SmartDeviceAvatar(device: device),
                    title: Text(device.displayName(context.t)),
                    subtitle: Text(device.status(context.t)),
                    value: _chosen.contains(device.id),
                    // One that can't be saved can still be left out.
                    onChanged:
                        !state.isSaving &&
                            (device.canBeSaved || _chosen.contains(device.id))
                        ? (isChosen) => setState(
                            () => isChosen!
                                ? _chosen.add(device.id)
                                : _chosen.remove(device.id),
                          )
                        : null,
                  ),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: .stretch,
                spacing: 8,
                children: [
                  if (problem != null)
                    Text(
                      problem,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  if (state.isSaving) const LinearProgressIndicator(),
                  FilledButton(
                    onPressed: isValid && !state.isSaving
                        ? () => context.read<EditPresetBloc>().add(
                            EditPresetEvent.submitted(
                              name: name,
                              devices: {for (final d in chosen) d.id},
                            ),
                          )
                        : null,
                    child: Text(context.t.rename.save),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _describe(Translations$presets$en t, Object error) =>
      switch (error) {
        DioException(response: Response(:final statusCode?)) =>
          switch (statusCode) {
            404 => t.gone,
            409 => t.nameTaken,
            422 => t.unsavableChosen,
            _ => t.actionFailed,
          },
        _ => t.actionFailed,
      };
}
