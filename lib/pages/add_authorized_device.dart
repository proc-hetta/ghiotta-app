import 'package:auto_route/auto_route.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ghiotta_app/blocs/add_authorized_device.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/widgets/closing.dart';
import 'package:ghiotta_app/widgets/qr_scan_view.dart';
import 'package:material_ui/material_ui.dart';

@RoutePage()
class AddAuthorizedDevicePage extends StatelessWidget {
  const AddAuthorizedDevicePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AddAuthorizedDeviceBloc>(
      create: (context) => AddAuthorizedDeviceBloc(apiRepo: context.read()),
      child: MultiBlocListener(
        listeners: [
          BlocListener<AddAuthorizedDeviceBloc, AddAuthorizedDeviceState>(
            listenWhen: (_, state) => state is AddAuthorizedDeviceAdded,
            listener: (context, _) => closeRoute(context),
          ),
          AdminLossListener(),
        ],
        child:
            BlocSelector<
              AddAuthorizedDeviceBloc,
              AddAuthorizedDeviceState,
              bool
            >(
              selector: (state) => state is AddAuthorizedDeviceScanning,
              builder: (context, isScanning) =>
                  isScanning ? const _ScanView() : const _FormView(),
            ),
      ),
    );
  }
}

class _ScanView extends StatelessWidget {
  const _ScanView();

  @override
  Widget build(BuildContext context) {
    final t = context.t.authorizedDevices;
    final isInvalid = context.select<AddAuthorizedDeviceBloc, bool>(
      (bloc) => switch (bloc.state) {
        AddAuthorizedDeviceScanning(:final isInvalid) => isInvalid,
        _ => false,
      },
    );
    return QrScanView(
      title: t.add,
      hint: isInvalid ? t.invalidCode : t.scanHint,
      isError: isInvalid,
      onScan: (code) => context.read<AddAuthorizedDeviceBloc>().add(
        AddAuthorizedDeviceEvent.codeScanned(code),
      ),
    );
  }
}

class _FormView extends StatefulWidget {
  const _FormView();

  @override
  State<_FormView> createState() => _FormViewState();
}

class _FormViewState extends State<_FormView> {
  final _nameController = TextEditingController();
  bool _isAdmin = false;

  String get _name => _nameController.text.trim();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() => context.read<AddAuthorizedDeviceBloc>().add(
    AddAuthorizedDeviceEvent.submitted(name: _name, admin: _isAdmin),
  );

  @override
  Widget build(BuildContext context) {
    final t = context.t.authorizedDevices;
    final state = context.watch<AddAuthorizedDeviceBloc>().state;
    final (isSaving, error) = switch (state) {
      AddAuthorizedDeviceEditing(:final isSaving, :final error) => (
        isSaving,
        error,
      ),
      // Closing.
      _ => (true, null),
    };
    return Scaffold(
      appBar: AppBar(title: Text(t.add)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _nameController,
              autofocus: true,
              enabled: !isSaving,
              textCapitalization: .sentences,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: t.newName,
                helperText: t.nameHint,
                errorText: switch (error) {
                  null => null,
                  DioException(response: Response(statusCode: 409)) =>
                    t.addTaken,
                  _ => t.actionFailed,
                },
              ),
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.admin_panel_settings_outlined),
            title: Text(t.admin),
            subtitle: Text(t.adminHint),
            value: _isAdmin,
            onChanged: isSaving
                ? null
                : (value) => setState(() => _isAdmin = value),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: .stretch,
              spacing: 8,
              children: [
                FilledButton(
                  onPressed: !isSaving && isValidAuthorizedDeviceName(_name)
                      ? _submit
                      : null,
                  child: Text(t.add),
                ),
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => context.read<AddAuthorizedDeviceBloc>().add(
                          const AddAuthorizedDeviceEvent.scanRequested(),
                        ),
                  child: Text(t.scanAgain),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
