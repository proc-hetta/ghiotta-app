import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiotta_app/app.dart';
import 'package:ghiotta_app/blocs/session.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/pages/connecting.dart';
import 'package:ghiotta_app/repos/api.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'helpers.dart';

void main() {
  testWidgets('starts from the remembered server', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(
      TranslationProvider(
        child: GhiottaApp(
          talker: silentTalker(),
          packageInfo: PackageInfo(
            appName: 'Ghiotta',
            packageName: 'test',
            version: '1.0.0',
            buildNumber: '1',
          ),
          sharedPreferences: FakePreferences(testServer),
        ),
      ),
    );
    await settle(tester);
    final context = tester.element(find.byType(ConnectingPage));
    expect(context.read<ApiRepo>().server, testServer);
    expect(
      context.read<SessionBloc>().state,
      SessionState.connecting(testServer),
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });
}
