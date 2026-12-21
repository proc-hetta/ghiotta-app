import 'package:auto_route/auto_route.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ghiotta_app/blocs/session.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:material_ui/material_ui.dart';

@RoutePage()
class NetworkDeniedPage extends StatelessWidget {
  const NetworkDeniedPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t.networkDenied;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              spacing: 24,
              children: [
                const Icon(Icons.wifi_find, size: 64),
                Text(t.title, textAlign: .center, style: textTheme.titleLarge),
                Text(t.message, textAlign: .center, style: textTheme.bodyLarge),
                FilledButton(
                  onPressed: () => context.read<SessionBloc>().add(
                    const SessionEvent.networkAccessRequested(),
                  ),
                  child: Text(t.allow),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
