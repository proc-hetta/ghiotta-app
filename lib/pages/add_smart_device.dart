import 'package:auto_route/auto_route.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ghiotta_app/blocs/add_smart_device.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/widgets/closing.dart';
import 'package:ghiotta_app/widgets/message.dart';
import 'package:ghiotta_app/widgets/qr_scan_view.dart';
import 'package:material_ui/material_ui.dart';

@RoutePage()
class AddSmartDevicePage extends StatelessWidget {
  const AddSmartDevicePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AddSmartDeviceBloc>(
      create: (context) => AddSmartDeviceBloc(apiRepo: context.read()),
      child: MultiBlocListener(
        listeners: [
          BlocListener<AddSmartDeviceBloc, AddSmartDeviceState>(
            listenWhen: (_, state) => state is AddSmartDeviceAdded,
            listener: (context, state) =>
                _finish(context, (state as AddSmartDeviceAdded).node),
          ),
          AdminLossListener(),
        ],
        child: BlocSelector<AddSmartDeviceBloc, AddSmartDeviceState, bool>(
          selector: (state) => state is AddSmartDeviceScanning,
          builder: (context, isScanning) =>
              isScanning ? const _ScanView() : const _FormView(),
        ),
      ),
    );
  }

  static void _finish(BuildContext context, CommissionedNode node) {
    final t = context.t.smartDevices;
    final notice = node.devices.isEmpty
        ? t.addedUnsupported
        : node.nameConflict
        ? t.addedUnnamed
        : null;
    if (notice != null) showMessage(context, notice);
    closeRoute(context);
  }
}

class _ScanView extends StatelessWidget {
  const _ScanView();

  @override
  Widget build(BuildContext context) {
    final t = context.t.smartDevices;
    final bloc = context.read<AddSmartDeviceBloc>();
    final isInvalid = context.select<AddSmartDeviceBloc, bool>(
      (bloc) => switch (bloc.state) {
        AddSmartDeviceScanning(:final isInvalid) => isInvalid,
        _ => false,
      },
    );
    return QrScanView(
      title: t.add,
      hint: isInvalid ? t.invalidCode : t.scanHint,
      isError: isInvalid,
      onScan: (code) => bloc.add(AddSmartDeviceEvent.codeScanned(code)),
      action: FilledButton.tonalIcon(
        onPressed: () => bloc.add(const AddSmartDeviceEvent.typingRequested()),
        icon: const Icon(Icons.keyboard),
        label: Text(t.typeCode),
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
  final _codeController = TextEditingController();
  final _nameController = TextEditingController();
  final _ssidController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _hasWifi = false;

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _ssidController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String get _name => _nameController.text.trim();

  bool _isValid({required bool isScanned}) =>
      (isScanned || isValidMatterCode(_codeController.text)) &&
      isLengthWithin(_name, 1, 60) &&
      (!_hasWifi || isLengthWithin(_ssidController.text, 1, 32));

  void _submit({required bool isScanned}) =>
      context.read<AddSmartDeviceBloc>().add(
        AddSmartDeviceEvent.submitted(
          code: isScanned ? null : _codeController.text,
          name: _name,
          wifi: _hasWifi
              ? WifiCredentials(
                  ssid: _ssidController.text,
                  password: _passwordController.text,
                )
              : null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final t = context.t.smartDevices;
    final colors = Theme.of(context).colorScheme;
    final (isScanned, isSaving, error) = switch (context
        .watch<AddSmartDeviceBloc>()
        .state) {
      AddSmartDeviceEditing(:final isScanned, :final isSaving, :final error) =>
        (isScanned, isSaving, error),
      // Closing.
      _ => (true, true, null),
    };
    void changed(String _) => setState(() {});
    return Scaffold(
      appBar: AppBar(title: Text(t.add)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (isScanned)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.check_circle, color: colors.primary),
              title: Text(t.codeScanned),
            )
          else
            TextField(
              controller: _codeController,
              autofocus: true,
              enabled: !isSaving,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: .next,
              onChanged: changed,
              decoration: InputDecoration(
                labelText: t.code,
                helperText: t.codeHint,
              ),
            ),
          const SizedBox(height: 16),
          TextField(
            controller: _nameController,
            autofocus: isScanned,
            enabled: !isSaving,
            textCapitalization: .sentences,
            onChanged: changed,
            decoration: InputDecoration(
              labelText: t.newName,
              helperText: t.newNameHint,
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t.wifi),
            subtitle: Text(t.wifiHint),
            value: _hasWifi,
            onChanged: isSaving
                ? null
                : (value) => setState(() => _hasWifi = value),
          ),
          if (_hasWifi) ...[
            TextField(
              controller: _ssidController,
              enabled: !isSaving,
              autocorrect: false,
              onChanged: changed,
              decoration: InputDecoration(labelText: t.ssid),
            ),
            TextField(
              controller: _passwordController,
              enabled: !isSaving,
              obscureText: true,
              decoration: InputDecoration(labelText: t.password),
            ),
          ],
          const SizedBox(height: 16),
          if (isSaving) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            Text(t.adding, textAlign: .center),
          ] else ...[
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  _describe(t, error),
                  style: TextStyle(color: colors.error),
                ),
              ),
            FilledButton(
              onPressed: _isValid(isScanned: isScanned)
                  ? () => _submit(isScanned: isScanned)
                  : null,
              child: Text(t.add),
            ),
            TextButton(
              onPressed: () => context.read<AddSmartDeviceBloc>().add(
                const AddSmartDeviceEvent.scanRequested(),
              ),
              child: Text(t.scanInstead),
            ),
          ],
        ],
      ),
    );
  }

  static String _describe(Translations$smartDevices$en t, Object error) =>
      switch (error) {
        DioException(response: Response(:final statusCode?)) =>
          switch (statusCode) {
            404 => t.notFound,
            400 || 422 => t.refused,
            504 => t.addTimeout,
            _ => t.addFailed,
          },
        DioException(type: .connectionError || .unknown || .receiveTimeout) =>
          t.addLost,
        _ => t.addFailed,
      };
}
