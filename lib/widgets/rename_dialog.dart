import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:material_ui/material_ui.dart';

/// Asks for a new name. Null when cancelled or left as it was.
Future<String?> showRenameDialog(
  BuildContext context, {
  required String name,
  required String hint,
  required bool Function(String name) isValid,
}) async {
  final newName = await showDialog<String>(
    context: context,
    // Closes with the session, like the page below.
    useRootNavigator: false,
    builder: (_) => _RenameDialog(name: name, hint: hint, isValid: isValid),
  );
  return newName == name ? null : newName;
}

class _RenameDialog extends StatefulWidget {
  final String name;
  final String hint;
  final bool Function(String name) isValid;

  const _RenameDialog({
    required this.name,
    required this.hint,
    required this.isValid,
  });

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _controller = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t.rename;
    return ValueListenableBuilder(
      valueListenable: _controller,
      builder: (context, value, _) {
        final name = value.text.trim();
        final isValid = widget.isValid(name);
        void submit() => Navigator.pop(context, name);
        return AlertDialog(
          title: Text(t.title),
          content: TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: .sentences,
            decoration: InputDecoration(
              labelText: t.name,
              helperText: widget.hint,
            ),
            onSubmitted: isValid ? (_) => submit() : null,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t.cancel),
            ),
            TextButton(onPressed: isValid ? submit : null, child: Text(t.save)),
          ],
        );
      },
    );
  }
}
