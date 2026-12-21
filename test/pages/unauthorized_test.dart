import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_zxing/scanner.dart';
import 'package:ghiotta_app/blocs/session.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/widgets/qr_scan_view.dart';
import 'package:ghiotta_app/pages/unauthorized.dart';
import 'package:ghiotta_app/repos/api.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../helpers.dart';

const _token = '7f0c1f0e-6a55-4c39-9d0f-0d6f1f5a2b11';

class _FakeApiRepo extends Fake implements ApiRepo {
  @override
  String? get authToken => _token;
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('the ${brightness.name} code can be scanned', (tester) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: TranslationProvider(
            child: MultiProvider(
              providers: [
                RepositoryProvider<ApiRepo>(create: (_) => _FakeApiRepo()),
                BlocProvider<SessionBloc>(
                  create: (_) =>
                      MockSessionBloc(SessionState.unauthorized(testServer)),
                ),
              ],
              child: MaterialApp(
                theme: ThemeData(
                  colorScheme: ColorScheme.fromSeed(
                    seedColor: Colors.green,
                    brightness: brightness,
                  ),
                ),
                home: const UnauthorizedPage(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final barcode = await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        return BarcodeReader(
          formats: const {BarcodeFormat.qrCode},
          options: codeReaderOptions,
        ).readPixels(
          PixelBuffer(
            bytes!.buffer.asUint8List(),
            width: image.width,
            height: image.height,
            layout: PixelLayout.rgba,
          ),
        );
      });
      expect(barcode?.text, _token);
    });
  }
}
