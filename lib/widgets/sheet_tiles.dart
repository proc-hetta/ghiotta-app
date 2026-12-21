import 'package:material_ui/material_ui.dart';

/// Tells that something went wrong.
class ErrorTile extends StatelessWidget {
  final String message;

  const ErrorTile(this.message, {super.key});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;
    return ListTile(
      leading: const Icon(Icons.error_outline),
      title: Text(message),
      iconColor: color,
      textColor: color,
    );
  }
}

/// Deletes something, after asking.
class DeleteTile extends StatelessWidget {
  final String title;
  final bool enabled;
  final bool isDeleting;
  final VoidCallback onTap;

  const DeleteTile({
    super.key,
    required this.title,
    required this.onTap,
    this.enabled = true,
    this.isDeleting = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;
    return ListTile(
      leading: isDeleting
          ? const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 3),
            )
          : const Icon(Icons.delete_outline),
      title: Text(title),
      iconColor: color,
      textColor: color,
      enabled: enabled && !isDeleting,
      onTap: onTap,
    );
  }
}
