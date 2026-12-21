import 'package:auto_route/auto_route.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ghiotta_app/blocs/session.dart';
import 'package:ghiotta_app/router.gr.dart';
import 'package:material_ui/material_ui.dart';

@RoutePage()
class RootWrapperPage extends StatelessWidget {
  const RootWrapperPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SessionBloc, SessionState>(
      builder: (context, state) => AutoRouter.declarative(
        routes: (_) => [
          switch (state) {
            SessionSearching() ||
            SessionConnecting() ||
            SessionFailed() => const ConnectingRoute(),
            SessionNetworkDenied() => const NetworkDeniedRoute(),
            SessionUnauthorized() => const UnauthorizedRoute(),
            SessionAuthenticated() => const MainStackRoute(),
          },
        ],
      ),
    );
  }
}
