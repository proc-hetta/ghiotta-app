import 'package:material_ui/material_ui.dart';

/// Chips under a label.
class Choices extends StatelessWidget {
  final String label;
  final List<Widget> children;

  const Choices({super.key, required this.label, required this.children});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Column(
      crossAxisAlignment: .start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 4),
        Wrap(spacing: 8, children: children),
      ],
    ),
  );
}
