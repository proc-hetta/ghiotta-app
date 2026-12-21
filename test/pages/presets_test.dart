import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghiotta_app/blocs/session.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/pages/edit_preset.dart';
import 'package:ghiotta_app/repos/devices.dart';
import 'package:material_ui/material_ui.dart';

import '../devices_server.dart';
import '../helpers.dart';

void main() {
  late FakeDevicesServer server;
  late MockSessionBloc session;

  Future<void> openPage(
    WidgetTester tester, {
    bool admin = true,
    bool empty = false,
  }) async {
    tester.view.physicalSize = const Size(1200, 2700);
    addTearDown(tester.view.reset);
    server = FakeDevicesServer([
      device('1:1', 'light', name: 'Lamp', fields: {'on': true}),
      device('2:1', 'relay', name: 'Heater', fields: {'on': false}),
      device('3:1', 'sensor', name: 'Door', fields: {'contact': true}),
      device('4:1', 'cover', name: 'Blind', fields: {'position': null}),
      device(
        '5:1',
        'thermostat',
        name: 'Radiator',
        fields: {'mode': 'heat', 'running': 'heating'},
      ),
    ]);
    if (!empty) {
      server.presets = [
        {
          'id': 2,
          'name': 'movie',
          'devices': [
            {
              'id': '1:1',
              'state': {
                'on': true,
                'brightness': 20,
                'color': {'mode': 'temperature', 'kelvin': 2700},
              },
            },
            {
              'id': '5:1',
              'state': {
                'mode': 'heat',
                'heating_setpoint': 21.5,
                'cooling_setpoint': 26.0,
              },
            },
          ],
        },
        {
          'id': 1,
          'name': 'Away',
          'devices': [
            {
              'id': '2:1',
              'state': {'on': false},
            },
          ],
        },
      ];
    }
    session = MockSessionBloc(authenticated(admin: admin));
    final apiRepo = fakeApiRepo(server);
    await pumpApp(
      tester,
      session: session,
      apiRepo: apiRepo,
      devicesRepo: DevicesRepo(
        talker: apiRepo.talker,
        apiRepo: apiRepo,
        appVisibility: createVisibility(),
      ),
    );
  }

  /// Stops the feed's timers.
  Future<void> closePage(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  Finder tile(String name) => find.widgetWithText(ListTile, name);
  Future<void> openSheet(WidgetTester tester, String name) => tap(
    tester,
    find.descendant(of: tile(name), matching: find.byTooltip('Details')),
  );
  final sheet = find.byType(BottomSheet);
  Finder inSheet(String text) =>
      find.descendant(of: sheet, matching: find.text(text));
  final save = find.widgetWithText(FilledButton, 'Save');
  bool canSave(WidgetTester tester) =>
      tester.widget<FilledButton>(save).onPressed != null;

  testWidgets('lists the presets by name', (tester) async {
    await openPage(tester);
    expect(find.text('Lamp, Radiator'), findsOneWidget);
    expect(
      tester.getTopLeft(tile('Away')).dy,
      lessThan(tester.getTopLeft(tile('movie')).dy),
    );
    server.send('preset_removed', {'id': 1});
    await settle(tester);
    expect(tile('Away'), findsNothing);
    await closePage(tester);
  });

  testWidgets('applies with a tap, and tells who did not follow', (
    tester,
  ) async {
    await openPage(tester, admin: false);
    expect(find.byType(FloatingActionButton), findsNothing);
    await tap(tester, tile('Away'));
    expect(server.requests.last, 'POST /presets/1/apply null');
    expect(find.text('Away applied'), findsOneWidget);
    expect(
      tester.getBottomLeft(find.byType(SnackBar)).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.byType(NavigationBar)).dy),
    );

    server.failing = {'5:1'};
    await tap(tester, tile('movie'));
    expect(
      find.text("movie applied, but these didn't respond: Radiator"),
      findsOneWidget,
    );

    server.intercept = (options) => options.path.contains('apply') ? 500 : null;
    await tap(tester, tile('Away'));
    expect(find.text('Something went wrong, try again'), findsOneWidget);
    await closePage(tester);
  });

  testWidgets('keeps the add button above the messages', (tester) async {
    await openPage(tester);
    await tap(tester, tile('Away'));
    expect(
      tester.getBottomLeft(find.byType(FloatingActionButton)).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.byType(SnackBar)).dy),
    );
    await closePage(tester);
  });

  testWidgets('shows what a preset holds', (tester) async {
    await openPage(tester, admin: false);
    await openSheet(tester, 'movie');
    expect(inSheet('On · 20%'), findsOneWidget);
    expect(inSheet('Heat · 21.5 °C'), findsOneWidget);
    expect(find.text('Rename'), findsNothing);
    expect(find.text('Delete'), findsNothing);
    session.emit(SessionState.unauthorized(testServer));
    await settle(tester);
    expect(sheet, findsNothing);
    await closePage(tester);
  });

  testWidgets('renames and deletes', (tester) async {
    await openPage(tester);
    await openSheet(tester, 'Away');
    server.intercept = (options) => options.method == 'PATCH' ? 409 : null;
    await tap(tester, inSheet('Rename'));
    await tester.enterText(find.byType(TextField), 'movie');
    await settle(tester);
    await tap(tester, find.text('Save'));
    expect(find.text('This name is already in use'), findsOneWidget);
    server.intercept = null;
    await tap(tester, inSheet('Rename'));
    await tester.enterText(find.byType(TextField), 'Gone out');
    await settle(tester);
    await tap(tester, find.text('Save'));
    expect(server.requests.last, 'PATCH /presets/1 {"name":"Gone out"}');
    expect(inSheet('Gone out'), findsOneWidget);
    expect(find.text('This name is already in use'), findsNothing);

    await tap(tester, inSheet('Delete'));
    expect(find.text('Delete Gone out?'), findsOneWidget);
    await tap(tester, find.text('Cancel'));
    expect(tile('Gone out'), findsWidgets);
    await tap(tester, inSheet('Delete'));
    await tap(tester, find.widgetWithText(TextButton, 'Delete'));
    expect(sheet, findsNothing);
    expect(tile('Gone out'), findsNothing);
    await closePage(tester);
  });

  testWidgets('closes the sheet and its dialog with the admin rights', (
    tester,
  ) async {
    await openPage(tester);
    await openSheet(tester, 'Away');
    await tap(tester, inSheet('Delete'));
    session.emit(authenticated(admin: false));
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(sheet, findsNothing);
    await closePage(tester);
  });

  testWidgets('saves a new preset', (tester) async {
    await openPage(tester, empty: true);
    expect(find.textContaining('then save them here'), findsOneWidget);
    await tap(tester, find.byTooltip('New preset'));
    // Nothing to save in a sensor, nor in a blind that is lost.
    expect(find.byType(CheckboxListTile), findsNWidgets(3));
    await tester.enterText(find.byType(TextField), ' Evening ');
    await settle(tester);
    expect(canSave(tester), isFalse);
    await tap(tester, find.widgetWithText(CheckboxListTile, 'Lamp'));
    await tap(tester, find.widgetWithText(CheckboxListTile, 'Radiator'));
    expect(canSave(tester), isTrue);

    // Offline ones can only be left out.
    server.change('5:1', {'online': false});
    await settle(tester);
    expect(canSave(tester), isFalse);
    expect(find.textContaining("can't be saved right now"), findsOneWidget);
    await tap(tester, find.widgetWithText(CheckboxListTile, 'Radiator'));
    expect(canSave(tester), isTrue);
    expect(
      tester
          .widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, 'Radiator'),
          )
          .onChanged,
      isNull,
    );

    server.intercept = (options) =>
        options.path.contains('presets') ? 409 : null;
    await tap(tester, save);
    expect(find.text('This name is already in use'), findsOneWidget);
    server.intercept = null;
    await tap(tester, save);
    expect(
      server.requests.last,
      'POST /presets {"name":"Evening","devices":["1:1"]}',
    );
    expect(find.byType(EditPresetPage), findsNothing);
    expect(tile('Evening'), findsOneWidget);
    await closePage(tester);
  });

  testWidgets('updates a preset to the current states', (tester) async {
    await openPage(tester);
    await openSheet(tester, 'movie');
    await tap(tester, inSheet('Update'));
    expect(find.byType(EditPresetPage), findsOneWidget);
    expect(sheet, findsNothing);
    bool isChosen(String name) => tester
        .widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, name))
        .value!;
    expect(isChosen('Lamp'), isTrue);
    expect(isChosen('Heater'), isFalse);
    await tap(tester, find.widgetWithText(CheckboxListTile, 'Radiator'));
    await tap(tester, find.widgetWithText(CheckboxListTile, 'Heater'));
    await tap(tester, save);
    expect(server.requests.last, 'PATCH /presets/2 {"devices":["2:1","1:1"]}');
    expect(find.text('Heater, Lamp'), findsOneWidget);
    await closePage(tester);
  });

  testWidgets('leaves the editor when no longer an admin', (tester) async {
    await openPage(tester);
    await tap(tester, find.byTooltip('New preset'));
    session.emit(authenticated(admin: false));
    await settle(tester);
    expect(find.byType(EditPresetPage), findsNothing);
    await closePage(tester);
  });

  testWidgets('fits a small phone in Italian', (tester) async {
    await openPage(tester);
    tester.view.physicalSize = const Size(960, 1700);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.it));
    await settle(tester);
    await tap(tester, find.byTooltip('Dettagli').first);
    await tester.binding.handlePopRoute();
    await settle(tester);
    await tap(tester, find.byTooltip('Nuovo preset'));
    expect(find.byType(EditPresetPage), findsOneWidget);
    await closePage(tester);
  });

  testWidgets('does not drop a device that cannot be saved', (tester) async {
    await openPage(tester);
    // As after a restart of the server.
    server.change('5:1', {'online': false, 'mode': null});
    await openSheet(tester, 'movie');
    await tap(tester, inSheet('Update'));
    final radiator = find.widgetWithText(CheckboxListTile, 'Radiator');
    expect(tester.widget<CheckboxListTile>(radiator).value, isTrue);
    expect(canSave(tester), isFalse);
    expect(find.textContaining("can't be saved right now"), findsOneWidget);
    await tap(tester, radiator);
    await tap(tester, save);
    expect(server.requests.last, 'PATCH /presets/2 {"devices":["1:1"]}');
    await closePage(tester);
  });

  testWidgets('tells a success from a failure in the sheet', (tester) async {
    await openPage(tester);
    // Slow enough to open the sheet meanwhile.
    for (final (failing, icon) in [
      (<String>{}, Icons.check),
      ({'2:1'}, Icons.error_outline),
    ]) {
      server
        ..failing = failing
        ..applying = Completer();
      await tap(tester, tile('Away'));
      await openSheet(tester, 'Away');
      server.applying!.complete();
      await settle(tester);
      expect(
        find.descendant(of: sheet, matching: find.byIcon(icon)),
        findsOneWidget,
      );
      await tester.binding.handlePopRoute();
      await settle(tester);
    }
    await closePage(tester);
  });
}
