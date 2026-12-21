import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/foundation.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/repos/local_network.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

@RoutePage()
class ConnectingPage extends StatefulWidget {
  const ConnectingPage({super.key});

  @override
  State<ConnectingPage> createState() => _ConnectingPageState();
}

class _ConnectingPageState extends State<ConnectingPage> {
  late final Timer _timer;
  bool _isLong = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(
      const Duration(seconds: 10),
      () => setState(() => _isLong = true),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t.connecting;
    final textTheme = Theme.of(context).textTheme;
    // It doesn't tell whether the user refused access to the network.
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: .min,
            spacing: 24,
            children: [
              const CircularProgressIndicator(),
              Text(t.searching, style: textTheme.titleMedium),
              if (_isLong) Text(isIos ? t.hintIos : t.hint, textAlign: .center),
              if (_isLong && isIos)
                TextButton(
                  onPressed: () =>
                      context.read<LocalNetworkRepo>().openSettings(),
                  child: Text(t.settings),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
