import 'package:auto_route/auto_route.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ghiotta_app/blocs/presets.dart';
import 'package:ghiotta_app/blocs/session.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/router.gr.dart';
import 'package:ghiotta_app/widgets/add_button.dart';
import 'package:ghiotta_app/widgets/feed_list.dart';
import 'package:ghiotta_app/widgets/message.dart';
import 'package:ghiotta_app/widgets/preset_description.dart';
import 'package:ghiotta_app/widgets/preset_sheet.dart';
import 'package:ghiotta_app/widgets/smart_device_description.dart';
import 'package:material_ui/material_ui.dart';

@RoutePage()
class PresetsPage extends StatelessWidget {
  const PresetsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<PresetsBloc>(
      create: (context) =>
          PresetsBloc(apiRepo: context.read(), devicesRepo: context.read()),
      child: const _PresetsView(),
    );
  }
}

class _PresetsView extends StatelessWidget {
  const _PresetsView();

  void _showOutcome(BuildContext context, PresetsState state) {
    // The sheet, which would cover it, shows it instead.
    if (!ModalRoute.of(context)!.isCurrent) return;
    showMessage(
      context,
      describePresetOutcome(context.t, state.outcome!, state.devices),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t.presets;
    final isAdmin = context.select<SessionBloc, bool>(
      (session) => session.state.isAdmin,
    );
    return Scaffold(
      appBar: AppBar(title: Text(context.t.dashboard.presets)),
      floatingActionButton: isAdmin
          ? AddButton(
              tooltip: t.add,
              onPressed: () => context.pushRoute(EditPresetRoute()),
            )
          : null,
      body: BlocConsumer<PresetsBloc, PresetsState>(
        listenWhen: (previous, current) =>
            current.outcome != null && previous.outcome != current.outcome,
        listener: _showOutcome,
        builder: (context, state) => FeedList(
          items: state.presets,
          isInterrupted: state.isInterrupted,
          isMatterConnected: state.isMatterConnected,
          loadFailed: t.loadFailed,
          empty: isAdmin ? t.emptyAdmin : t.empty,
          buildItem: (preset) => _PresetTile(
            preset: preset,
            devices: state.devices,
            isApplying: state.applying.contains(preset.id),
          ),
        ),
      ),
    );
  }
}

class _PresetTile extends StatelessWidget {
  final Preset preset;
  final Map<DeviceId, DeviceState> devices;
  final bool isApplying;

  const _PresetTile({
    required this.preset,
    required this.devices,
    required this.isApplying,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: PresetAvatar(
        preset: preset,
        devices: devices,
        isApplying: isApplying,
      ),
      title: Text(preset.name, maxLines: 2, overflow: .ellipsis),
      subtitle: Text(
        [
          for (final entry in preset.devices)
            ?devices[entry.id]?.displayName(context.t),
        ].join(', '),
        maxLines: 1,
        overflow: .ellipsis,
      ),
      trailing: IconButton(
        icon: const Icon(Icons.more_vert),
        tooltip: context.t.presets.details,
        onPressed: () => showPresetSheet(context, id: preset.id),
      ),
      onTap: isApplying
          ? null
          : () => context.read<PresetsBloc>().add(
              PresetsEvent.applyRequested(preset.id),
            ),
    );
  }
}
