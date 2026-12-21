import 'dart:io';

import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:ghiotta_app/app.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talker_bloc_logger/talker_bloc_logger_observer.dart';
import 'package:talker_flutter/talker_flutter.dart';

/// Also trusts the certificates that the home Traefik gets from the Prochetta
/// CA, which phones don't know.
Future<void> trustCertificateAuthority() async {
  final certificate = await rootBundle.load('assets/ca/prochetta_root_ca.pem');
  SecurityContext.defaultContext.setTrustedCertificatesBytes(
    certificate.buffer.asUint8List(
      certificate.offsetInBytes,
      certificate.lengthInBytes,
    ),
  );
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocaleSettings.useDeviceLocale();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final talker = TalkerFlutter.init(
    logger: TalkerLogger(filter: LogLevelFilter(LogLevel.debug)),
    settings: TalkerSettings(
      // Logs tell what happens at home, and nobody reads those of a release.
      enabled: !kReleaseMode,
      maxHistoryItems: 10000,
      timeFormat: TimeFormat.yearMonthDayAndTime,
    ),
  );
  Bloc.observer = TalkerBlocObserver(talker: talker);

  final packageInfo = await PackageInfo.fromPlatform();
  talker.info(
    '*** Ghiotta ${packageInfo.version} ***\n'
    'Package info:\n'
    '  appName: ${packageInfo.appName}\n'
    '  packageName: ${packageInfo.packageName}\n'
    '  version: ${packageInfo.version}\n'
    '  buildNumber: ${packageInfo.buildNumber}',
  );

  await trustCertificateAuthority();

  final sharedPreferences = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(),
  );

  talker.info('Preloading finished');
  talker.info('Executing main app');

  runApp(
    TranslationProvider(
      child: GhiottaApp(
        talker: talker,
        packageInfo: packageInfo,
        sharedPreferences: sharedPreferences,
      ),
    ),
  );
}
