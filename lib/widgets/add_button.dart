import 'package:material_ui/material_ui.dart';

/// The main button of a tab. Lists need [clearance] below their last item.
class AddButton extends StatelessWidget {
  static const clearance = EdgeInsets.only(bottom: 88);

  final String tooltip;
  final VoidCallback onPressed;

  const AddButton({super.key, required this.tooltip, required this.onPressed});

  @override
  Widget build(BuildContext context) => FloatingActionButton(
    // Tabs are kept alive, and two buttons can't share the default tag.
    heroTag: null,
    onPressed: onPressed,
    tooltip: tooltip,
    child: const Icon(Icons.add),
  );
}
