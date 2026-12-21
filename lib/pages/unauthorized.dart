import 'package:auto_route/auto_route.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ghiotta_app/blocs/session.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/repos/api.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

@RoutePage()
class UnauthorizedPage extends StatelessWidget {
  const UnauthorizedPage({super.key});

  @override
  Widget build(BuildContext context) => BlocBuilder<SessionBloc, SessionState>(
    // Another server has another token. While this page leaves the screen, it
    // stays as it is.
    buildWhen: (_, state) => state is SessionUnauthorized,
    builder: (context, _) => _build(context, context.read<ApiRepo>().authToken),
  );

  Widget _build(BuildContext context, String? token) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              spacing: 24,
              children: [
                if (token != null)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: PrettyQrView.data(
                      data: token,
                      decoration: PrettyQrDecoration(
                        shape: PrettyQrSquaresSymbol(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                        quietZone: PrettyQrQuietZone.standard,
                      ),
                    ),
                  ),
                Text(
                  context.t.unauthorized.showQrCode,
                  textAlign: .center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
