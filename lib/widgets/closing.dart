import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ghiotta_app/blocs/session.dart';
import 'package:material_ui/material_ui.dart';

/// Closes the page or sheet that [context] is in, and any dialog on it.
void closeRoute(BuildContext context) {
  final route = ModalRoute.of(context)!;
  // Unless already closing.
  if (!route.isActive) return;
  Navigator.of(context)
    ..popUntil((other) => other == route)
    ..pop();
}

/// Closes the page or sheet it is in when the user stops being an admin.
class AdminLossListener extends BlocListener<SessionBloc, SessionState> {
  AdminLossListener({super.key, super.child})
    : super(
        listenWhen: (previous, current) => previous.isAdmin && !current.isAdmin,
        listener: (context, _) => closeRoute(context),
      );
}
