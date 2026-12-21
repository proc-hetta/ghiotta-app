import 'package:flutter_zxing/scanner.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:material_ui/material_ui.dart';

/// Also reads light on dark codes, i.e. those shown in dark mode.
final codeReaderOptions = const ReaderOptions.camera().copyWith(
  tryInvert: true,
);

/// A full-screen page that scans QR codes. [onScan] may get the same code
/// several times.
class QrScanView extends StatefulWidget {
  final String title;

  /// Shown at the bottom, highlighted if [isError].
  final String hint;
  final bool isError;
  final ValueChanged<String> onScan;

  /// An alternative to scanning, available without a camera too.
  final Widget? action;

  const QrScanView({
    super.key,
    required this.title,
    required this.hint,
    this.isError = false,
    required this.onScan,
    this.action,
  });

  @override
  State<QrScanView> createState() => _QrScanViewState();
}

class _QrScanViewState extends State<QrScanView> {
  final _controller = ScannerController(
    formats: const {BarcodeFormat.qrCode},
    options: codeReaderOptions,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t.scanner;
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
      ),
      body: BarcodeScanner(
        controller: _controller,
        theme: ScannerTheme(accent: Theme.of(context).colorScheme.primary),
        onDetect: (capture) => widget.onScan(capture.barcode.text),
        foregroundBuilder: (context, layout) => layout.state.error != null
            ? const SizedBox.shrink()
            : Positioned(
                left: 24,
                right: 24,
                // Not below the scan window: on a small screen there may be no
                // room left.
                bottom: MediaQuery.paddingOf(context).bottom + 32,
                child: Column(
                  mainAxisSize: .min,
                  spacing: 16,
                  children: [
                    IgnorePointer(
                      child: Text(
                        widget.hint,
                        textAlign: .center,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: widget.isError
                                  ? Colors.orangeAccent
                                  : Colors.white,
                            ),
                      ),
                    ),
                    ?widget.action,
                  ],
                ),
              ),
        errorBuilder: (context, error) => Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: .min,
              spacing: 16,
              children: [
                Text(
                  error is CameraPermissionException
                      ? t.cameraDenied
                      : t.cameraFailed,
                  textAlign: .center,
                  style: const TextStyle(color: Colors.white),
                ),
                FilledButton(
                  onPressed: _controller.start,
                  child: Text(t.retry),
                ),
                ?widget.action,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
