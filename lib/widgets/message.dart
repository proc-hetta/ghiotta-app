import 'package:material_ui/material_ui.dart';

/// Shows [text] at the bottom, in place of the message already there.
void showMessage(BuildContext context, String text) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
