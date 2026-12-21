import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/widgets/add_button.dart';
import 'package:material_ui/material_ui.dart';

/// A list kept current by the server, with a notice when it may be old.
class FeedList<T> extends StatelessWidget {
  /// Null until loaded.
  final List<T>? items;
  final bool isInterrupted;
  final bool isMatterConnected;
  final String loadFailed;
  final String empty;
  final Widget Function(T item) buildItem;

  const FeedList({
    super.key,
    required this.items,
    required this.isInterrupted,
    required this.isMatterConnected,
    required this.loadFailed,
    required this.empty,
    required this.buildItem,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (isInterrupted || !isMatterConnected)
          _Notice(isInterrupted: isInterrupted),
        Expanded(
          child: switch (items) {
            null when isInterrupted => Center(child: Text(loadFailed)),
            null => const Center(child: CircularProgressIndicator()),
            [] => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(empty, textAlign: .center),
              ),
            ),
            final items => ListView.builder(
              padding: AddButton.clearance,
              itemCount: items.length,
              itemBuilder: (_, index) => buildItem(items[index]),
            ),
          },
        ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  final bool isInterrupted;

  const _Notice({required this.isInterrupted});

  @override
  Widget build(BuildContext context) {
    final t = context.t.smartDevices;
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.errorContainer,
      child: ListTile(
        dense: true,
        leading: Icon(isInterrupted ? Icons.cloud_off : Icons.link_off),
        title: Text(isInterrupted ? t.reconnecting : t.matterDown),
        iconColor: colors.onErrorContainer,
        textColor: colors.onErrorContainer,
      ),
    );
  }
}
