import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:material_ui/material_ui.dart';

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async {
  final isConfirmed = await showDialog<bool>(
    context: context,
    // Closes with the session, like the page below.
    useRootNavigator: false,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.t.rename.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return isConfirmed ?? false;
}
