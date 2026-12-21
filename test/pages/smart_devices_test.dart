import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_zxing/scanner.dart';
import 'package:ghiotta_app/blocs/add_smart_device.dart';
import 'package:ghiotta_app/blocs/session.dart';
import 'package:ghiotta_app/i18n/strings.g.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:ghiotta_app/pages/add_smart_device.dart';
import 'package:ghiotta_app/pages/dashboard/smart_devices.dart';
import 'package:ghiotta_app/repos/devices.dart';
import 'package:material_ui/material_ui.dart';

import '../devices_server.dart';
import '../helpers.dart';

final _home = [
  device(
    '1:1',
    'light',
    name: 'Lamp',
    actions: onOff,
    fields: {'on': true, 'brightness': 60, 'fade_seconds': 0.0},
  ),
  device(
    '2:1',
    'relay',
    name: 'Coffee machine',
    actions: onOff,
    fields: {'on': false, 'subtype': 'plug'},
  ),
  device('2:2', 'relay', name: 'Boiler', fields: {'on': false}),
  device(
    '3:1',
    'thermostat',
    name: 'Studio AC',
    actions: onOff,
    fields: {
      'on': true,
      'subtype': 'air_conditioner',
      'mode': 'cool',
      'running': 'cooling',
      'temperature': 24.04,
    },
  ),
  device('4:1', 'sensor', name: 'Door', fields: {'contact': false}),
  device(
    '4:2',
    'sensor',
    name: 'Broken',
    fields: {'temperature': null, 'battery': 9},
  ),
  device('5:1', 'cover', name: 'Blinds', fields: {'position': 30}),
  device('6:1', 'light', actions: onOff, fields: {'on': true, 'online': false}),
];

void main() {
  late FakeDevicesServer server;
  late MockSessionBloc session;

  Future<void> openPage(WidgetTester tester, {bool admin = true}) async {
    tester.view.physicalSize = const Size(1200, 2700);
    addTearDown(tester.view.reset);
    server = FakeDevicesServer([
      for (final device in _home) {...device},
    ]);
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
    await tap(tester, find.text('Devices'));
  }

  /// Stops the feed's timers.
  Future<void> closePage(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  Finder tile(String name) => find.widgetWithText(ListTile, name);
  Finder inTile(String name, Finder finder) =>
      find.descendant(of: tile(name), matching: finder);
  bool switchOf(WidgetTester tester, String name) =>
      tester.widget<Switch>(inTile(name, find.byType(Switch))).value;

  testWidgets('shows what each device is and how it is doing', (tester) async {
    await openPage(tester);
    for (final (name, icon, kind, status) in [
      ('Lamp', Icons.lightbulb, 'Light', 'On · 60%'),
      ('Coffee machine', Icons.power_outlined, 'Plug', 'Off'),
      ('Boiler', Icons.toggle_off_outlined, 'Switch', 'Off'),
      ('Studio AC', Icons.ac_unit, 'Air conditioner', 'Cooling · 24 °C'),
      ('Door', Icons.meeting_room_outlined, 'Door or window sensor', 'Open'),
      (
        'Broken',
        Icons.device_thermostat,
        'Thermometer',
        'No reading · Battery 9%',
      ),
      ('Blinds', Icons.blinds, 'Blind', '30% open'),
      ('Light 6:1', Icons.lightbulb, 'Light', 'Offline'),
    ]) {
      expect(inTile(name, find.byIcon(icon)), findsOneWidget, reason: name);
      expect(inTile(name, find.byTooltip(kind)), findsOneWidget, reason: name);
      expect(inTile(name, find.text(status)), findsOneWidget, reason: name);
    }
    expect(tester.takeException(), isNull);
    await closePage(tester);
  });

  testWidgets('has a switch only where on and off work', (tester) async {
    await openPage(tester);
    for (final (name, count) in [
      ('Lamp', 1),
      ('Coffee machine', 1),
      ('Studio AC', 1),
      ('Light 6:1', 1),
      ('Boiler', 0),
      ('Door', 0),
      ('Blinds', 0),
    ]) {
      expect(
        inTile(name, find.byType(Switch)),
        findsNWidgets(count),
        reason: name,
      );
    }
    final offline = inTile('Light 6:1', find.byType(Switch));
    expect(tester.widget<Switch>(offline).onChanged, isNull);
    await closePage(tester);
  });

  testWidgets('moves the switch at once, and back when it fails', (
    tester,
  ) async {
    await openPage(tester);
    await tester.tap(inTile('Lamp', find.byType(Switch)));
    await tester.pump();
    await tester.pump();
    expect(switchOf(tester, 'Lamp'), isFalse);
    expect(inTile('Lamp', find.text('Off')), findsOneWidget);
    await settle(tester);
    expect(switchOf(tester, 'Lamp'), isFalse);
    expect(server.requests.last, 'POST /devices/1:1/actions {"action":"off"}');

    server.intercept = (options) =>
        options.path.contains('actions') ? 504 : null;
    await tap(tester, inTile('Lamp', find.byType(Switch)));
    expect(switchOf(tester, 'Lamp'), isFalse);
    expect(find.text("Lamp didn't respond, try again"), findsOneWidget);
    await closePage(tester);
  });

  testWidgets('follows changes made elsewhere', (tester) async {
    await openPage(tester);
    server.change('2:1', {'on': true});
    await settle(tester);
    expect(switchOf(tester, 'Coffee machine'), isTrue);
    server.send('connection', {'connected': false});
    await settle(tester);
    expect(
      find.text("The server can't reach the devices right now"),
      findsOneWidget,
    );
    await closePage(tester);
  });

  testWidgets('renames from the sheet, for admins only', (tester) async {
    await openPage(tester);
    await tap(tester, tile('Lamp'));
    final sheet = find.byType(BottomSheet);
    Finder inSheet(String text) =>
        find.descendant(of: sheet, matching: find.text(text));
    expect(inSheet('Light · On · 60%'), findsOneWidget);
    server.change('1:1', {'brightness': 40});
    await settle(tester);
    expect(inSheet('Light · On · 40%'), findsOneWidget);

    Future<void> rename(String name) async {
      await tap(tester, inSheet('Rename'));
      await tester.enterText(find.byType(TextField), name);
      await settle(tester);
      await tap(tester, find.text('Save'));
    }

    server.intercept = (options) => options.path.endsWith('name') ? 409 : null;
    await rename('Boiler');
    // Only in the sheet: it would cover a snack bar.
    expect(find.text('This name is already in use'), findsOneWidget);
    expect(inSheet('This name is already in use'), findsOneWidget);

    server.intercept = null;
    await rename('Desk lamp');
    expect(inSheet('Desk lamp'), findsOneWidget);
    expect(find.text('This name is already in use'), findsNothing);
    await tester.tapAt(const Offset(20, 60));
    await settle(tester);
    expect(sheet, findsNothing);
    expect(tile('Desk lamp'), findsOneWidget);
    await closePage(tester);

    await openPage(tester, admin: false);
    expect(find.byType(FloatingActionButton), findsNothing);
    await tap(tester, tile('Lamp'));
    expect(sheet, findsOneWidget);
    expect(find.text('Rename'), findsNothing);
    // Another check of the session changes nothing.
    session.emit(
      SessionState.authenticated(
        testServer,
        const AuthorizedDevice(id: 1, name: 'New', admin: false, enabled: true),
      ),
    );
    await settle(tester);
    expect(sheet, findsOneWidget);
    session.emit(SessionState.unauthorized(testServer));
    await settle(tester);
    expect(sheet, findsNothing);
    expect(tester.takeException(), isNull);
    await closePage(tester);
  });

  group('controls', () {
    Future<void> openSheet(
      WidgetTester tester,
      String kind,
      List<String> actions,
      Map<String, dynamic> fields,
    ) async {
      await openPage(tester);
      server.send('device', {
        'device': device(
          '1:1',
          kind,
          name: 'Lamp',
          actions: actions,
          fields: fields,
        ),
      });
      server.devices[0] = device(
        '1:1',
        kind,
        name: 'Lamp',
        actions: actions,
        fields: fields,
      );
      await settle(tester);
      await tap(tester, tile('Lamp'));
    }

    Slider slider(WidgetTester tester, int index) =>
        tester.widget(find.byType(Slider).at(index));

    /// Where [value] is on the slider.
    Future<void> slide(WidgetTester tester, int index, double value) async {
      final finder = find.byType(Slider).at(index);
      final Slider(:min, :max) = tester.widget<Slider>(finder);
      final box = tester.getRect(finder).deflate(24);
      final to = box.left + box.width * (value - min) / (max - min);
      await tester.tapAt(Offset(to, box.center.dy));
      await tester.pump(const Duration(milliseconds: 50));
    }

    String last() => server.requests.last.split('/actions ').last;

    const colored = [
      ...onOff,
      'set_brightness',
      'set_color_temperature',
      'set_color_hs',
      'set_color_xy',
      'set_color_loop',
      'trigger_effect',
    ];
    const lamp = {
      'on': true,
      'brightness': 60,
      'color_temperature': {
        'kelvin': 4000,
        'min_kelvin': 2000,
        'max_kelvin': 6500,
      },
      'color': {'mode': 'hs', 'hue': 120, 'saturation': 100},
      'color_loop': false,
    };

    testWidgets('sets the brightness', (tester) async {
      await openSheet(tester, 'light', colored, lamp);
      expect(slider(tester, 0).value, 60);
      await slide(tester, 0, 1);
      expect(last(), '{"brightness":1,"action":"set_brightness"}');
      // Stays there while the light is on its way.
      server.change('1:1', {'brightness': 40});
      await settle(tester);
      expect(slider(tester, 0).value, 1);
      server.change('1:1', {'brightness': 1});
      await settle(tester);
      server.change('1:1', {'brightness': 80});
      await settle(tester);
      expect(slider(tester, 0).value, 80);

      // Goes back when the light doesn't follow.
      await slide(tester, 0, 30);
      await tester.pump(const Duration(seconds: 5));
      expect(slider(tester, 0).value, 80);
      await closePage(tester);
    });

    testWidgets('sets the colour', (tester) async {
      await openSheet(tester, 'light', colored, lamp);
      await slide(tester, 1, 2000);
      expect(last(), '{"kelvin":2000,"action":"set_color_temperature"}');
      expect(slider(tester, 2).value, closeTo(120, 1));
      await slide(tester, 2, 240);
      expect(
        last(),
        matches(
          r'^{"hue":2(39|40|41),"saturation":100,"action":"set_color_hs"}$',
        ),
      );
      // Only a light in white: a hue gives it a colour.
      server.change('1:1', {
        'color': {'mode': 'temperature'},
      });
      await tester.pump(const Duration(seconds: 5));
      expect(slider(tester, 3).value, 0);
      await slide(tester, 2, 60);
      expect(last(), contains('"saturation":100'));
      await closePage(tester);
    });

    testWidgets('sets the colour of lights without hues', (tester) async {
      await openSheet(
        tester,
        'light',
        [...onOff, 'set_color_xy'],
        {
          'on': true,
          'color': {'mode': 'xy', 'x': 0.64, 'y': 0.33},
        },
      );
      expect(find.byType(Slider), findsNWidgets(2));
      expect(slider(tester, 0).value, closeTo(0, 2));
      await slide(tester, 0, 120);
      expect(last(), contains('"action":"set_color_xy"'));
      expect(last(), matches(r'"x":0\.(3|29|30\d*),"y":0\.(6|59|60\d*),'));
      expect(find.text('Effects'), findsNothing);
      await closePage(tester);
    });

    testWidgets('starts and stops effects', (tester) async {
      await openSheet(tester, 'light', colored, lamp);
      final cycle = find.widgetWithText(FilterChip, 'Color cycle');
      bool isCycling() => tester.widget<FilterChip>(cycle).selected;
      expect(isCycling(), isFalse);
      expect(find.byIcon(Icons.autorenew), findsOneWidget);
      await tap(tester, cycle);
      expect(last(), '{"active":true,"action":"set_color_loop"}');
      server.change('1:1', {'color_loop': true});
      await settle(tester);
      expect(isCycling(), isTrue);
      // On the chip, in the sheet's header and in the tile below.
      expect(find.byIcon(Icons.autorenew), findsNWidgets(3));
      expect(find.text('On · 60% · Color cycle'), findsOneWidget);
      await tap(tester, cycle);
      expect(last(), '{"active":false,"action":"set_color_loop"}');
      await tap(tester, find.text('Blink'));
      expect(last(), '{"effect":"blink","action":"trigger_effect"}');

      // Off, there is nothing to see: no badge, nor starting.
      server.change('1:1', {'on': false, 'color_loop': false});
      await settle(tester);
      expect(find.byIcon(Icons.autorenew), findsOneWidget);
      expect(tester.widget<FilterChip>(cycle).onSelected, isNull);
      await closePage(tester);
    });

    testWidgets('moves blinds', (tester) async {
      await openSheet(
        tester,
        'cover',
        ['open', 'close', 'stop', 'set_position', 'set_tilt'],
        {'position': 30, 'target_position': 30, 'tilt': 50, 'moving': false},
      );
      await tap(tester, find.widgetWithText(FilledButton, 'Open'));
      expect(last(), '{"action":"open"}');
      await tap(tester, find.text('Stop'));
      expect(last(), '{"action":"stop"}');
      await slide(tester, 0, 100);
      expect(last(), '{"position":100,"action":"set_position"}');
      await slide(tester, 1, 0);
      expect(last(), '{"tilt":0,"action":"set_tilt"}');
      await closePage(tester);
    });

    testWidgets('sets thermostats and fans', (tester) async {
      await openSheet(
        tester,
        'thermostat',
        [
          'set_mode',
          'set_heating_setpoint',
          'set_cooling_setpoint',
          'set_fan_mode',
        ],
        {
          'mode': 'heat',
          'modes': ['off', 'heat', 'cool', 'auto'],
          'heating_setpoint': {'celsius': 20.0, 'min': 7.0, 'max': 30.0},
          'cooling_setpoint': {'celsius': 26.0, 'min': 16.0, 'max': 32.0},
          'fan_mode': 'low',
          'fan_modes': ['off', 'low', 'high'],
        },
      );
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Heat'))
            .selected,
        isTrue,
      );
      await tap(tester, find.widgetWithText(ChoiceChip, 'Cool'));
      expect(last(), '{"mode":"cool","action":"set_mode"}');
      await slide(tester, 0, 18.5);
      expect(last(), '{"celsius":18.5,"action":"set_heating_setpoint"}');
      await tap(tester, find.widgetWithText(ChoiceChip, 'High'));
      expect(last(), '{"fan_mode":"high","action":"set_fan_mode"}');
      await closePage(tester);
    });

    testWidgets('switches on for some time', (tester) async {
      await openSheet(tester, 'relay', [...onOff, 'on_for'], {'on': false});
      await tap(tester, find.text('15 min'));
      expect(
        server.requests.last,
        'POST /devices/1:1/actions {"seconds":900,"action":"on_for"}',
      );
      final notice = find.textContaining('at least 15 min');
      expect(notice, findsOneWidget);
      server.change('1:1', {'on': true});
      await settle(tester);
      expect(notice, findsOneWidget);
      server.change('1:1', {'on': false});
      await settle(tester);
      expect(notice, findsNothing);

      server.intercept = (_) => 504;
      await tap(tester, find.text('5 min'));
      expect(find.textContaining('at least'), findsNothing);
      expect(find.textContaining("didn't respond"), findsOneWidget);
      server.intercept = null;
      await closePage(tester);
    });

    testWidgets('sets what happens after a power cut, for admins only', (
      tester,
    ) async {
      await openSheet(
        tester,
        'relay',
        [...onOff, 'set_power_on_behavior'],
        {'on': false, 'power_on_behavior': 'toggle'},
      );
      Finder chip(String label) => find.widgetWithText(ChoiceChip, label);
      bool isSelected(String label) =>
          tester.widget<ChoiceChip>(chip(label)).selected;
      expect(isSelected('The opposite'), isTrue);
      await tap(tester, chip('As before'));
      expect(
        server.requests.last,
        'POST /devices/1:1/actions '
        '{"power_on_behavior":"previous","action":"set_power_on_behavior"}',
      );
      server.change('1:1', {'power_on_behavior': 'previous'});
      await settle(tester);
      expect(isSelected('As before'), isTrue);
      expect(chip('The opposite'), findsNothing);
      session.emit(authenticated(admin: false));
      await settle(tester);
      await tap(tester, find.text('Devices'));
      await tap(tester, tile('Lamp'));
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.text('Remove'), findsNothing);
      await closePage(tester);
    });

    testWidgets('identifies', (tester) async {
      await openSheet(tester, 'sensor', ['identify'], {'contact': true});
      await tap(tester, find.text('Identify'));
      expect(
        server.requests.last,
        'POST /devices/1:1/actions {"seconds":10,"action":"identify"}',
      );
      await closePage(tester);
    });

    testWidgets('are out of reach while offline, and show failures', (
      tester,
    ) async {
      await openSheet(tester, 'light', colored, lamp);
      server.intercept = (options) =>
          options.path.contains('actions') ? 504 : null;
      await slide(tester, 0, 30);
      await settle(tester);
      expect(find.text("Lamp didn't respond, try again"), findsOneWidget);
      final sent = server.requests.length;
      server.change('1:1', {'online': false});
      await settle(tester);
      await slide(tester, 0, 90);
      expect(server.requests, hasLength(sent));
      await closePage(tester);
    });
  });

  testWidgets('removes a device with the others of its node', (tester) async {
    await openPage(tester);
    await tap(tester, tile('Boiler'));
    await tap(tester, find.text('Remove'));
    expect(find.text('Remove Boiler?'), findsOneWidget);
    expect(find.textContaining('go too: Coffee machine'), findsOneWidget);
    expect(find.textContaining('offline'), findsNothing);
    await tap(tester, find.text('Cancel'));
    expect(server.requests.where((r) => r.startsWith('DELETE')), isEmpty);

    Future<void> confirm() async {
      await tap(tester, find.widgetWithText(ListTile, 'Remove'));
      await tap(tester, find.widgetWithText(TextButton, 'Remove'));
    }

    server.intercept = (_) => 504;
    await confirm();
    expect(find.textContaining("Boiler isn't answering"), findsOneWidget);
    server.intercept = (_) => 502;
    await confirm();
    expect(find.text("Couldn't remove Boiler, try again"), findsOneWidget);
    server.intercept = null;
    await confirm();
    expect(server.requests.last, 'DELETE /matter/nodes/2 null');
    expect(find.byType(BottomSheet), findsNothing);
    expect(tile('Boiler'), findsNothing);
    expect(tile('Coffee machine'), findsNothing);
    expect(tile('Lamp'), findsOneWidget);

    await tap(tester, find.widgetWithText(ListTile, 'Offline'));
    await tap(tester, find.text('Remove'));
    expect(find.textContaining("won't know it was removed"), findsOneWidget);
    expect(find.textContaining('go too'), findsNothing);
    await closePage(tester);
  });

  testWidgets('closes the sheet and its dialog when they lose their purpose', (
    tester,
  ) async {
    for (final lose in [
      () => server.send('removed', {'id': '1:1'}),
      () => session.emit(authenticated(admin: false)),
      () => session.emit(SessionState.unauthorized(testServer)),
    ]) {
      await openPage(tester);
      await tap(tester, tile('Lamp'));
      await tap(tester, find.text('Rename'));
      expect(find.byType(AlertDialog), findsOneWidget);
      lose();
      await settle(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(BottomSheet), findsNothing);
      expect(tester.takeException(), isNull);
      await closePage(tester);
    }
  });

  testWidgets('opens the add page with both tabs built', (tester) async {
    // Both have a button: their hero tags must not clash.
    await openPage(tester);
    await tap(tester, find.text('Users'));
    await tap(tester, find.text('Devices').last);
    await tap(tester, find.byTooltip('Add a device'));
    expect(find.byType(AddSmartDevicePage), findsOneWidget);
    expect(tester.takeException(), isNull);
    await closePage(tester);
  });

  testWidgets('adds a device by typing its code', (tester) async {
    await openPage(tester);
    await tap(tester, find.byTooltip('Add a device'));
    // There is no camera in tests: typing must still be possible.
    await tap(tester, find.text('Enter the code by hand'));
    final add = find.widgetWithText(FilledButton, 'Add a device');
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '123');
    await tester.enterText(fields.at(1), 'Desk');
    await settle(tester);
    expect(tester.widget<FilledButton>(add).onPressed, isNull);

    await tester.enterText(fields.at(0), '3497-0112-332');
    await settle(tester);
    server.intercept = (options) =>
        options.path.contains('commission') ? 404 : null;
    await tap(tester, add);
    expect(find.textContaining('No device answered'), findsOneWidget);
    // Nothing typed is lost.
    expect(find.text('3497-0112-332'), findsOneWidget);

    server.intercept = null;
    await tap(tester, add);
    expect(find.byType(AddSmartDevicePage), findsNothing);
    expect(find.byType(SmartDevicesPage), findsOneWidget);
    expect(tile('Desk'), findsOneWidget);
    expect(server.requests.last, contains('"set_fade"'));
    await closePage(tester);
  });

  testWidgets('explains why a device was not added', (tester) async {
    await openPage(tester);
    await tap(tester, find.byTooltip('Add a device'));
    await tap(tester, find.text('Enter the code by hand'));
    await tester.enterText(find.byType(TextField).at(0), '34970112332');
    await tester.enterText(find.byType(TextField).at(1), 'Desk');
    await settle(tester);
    for (final (failure, text) in [
      (422, 'The code is wrong or the device was refused'),
      (504, 'The device took too long to answer, try again'),
      (500, "The device couldn't be added, try again"),
      (const SocketException('Closed'), 'Connection lost. The device may'),
    ]) {
      server.intercept = (options) =>
          options.path.contains('commission') ? failure : null;
      await tap(tester, find.widgetWithText(FilledButton, 'Add a device'));
      expect(find.textContaining(text), findsOneWidget, reason: '$failure');
    }
    server
      ..intercept = null
      ..nameConflict = true;
    await tap(tester, find.widgetWithText(FilledButton, 'Add a device'));
    expect(find.byType(AddSmartDevicePage), findsNothing);
    expect(
      find.textContaining('Device added without its name'),
      findsOneWidget,
    );
    await closePage(tester);
  });

  testWidgets('fits a small phone in Italian', (tester) async {
    await openPage(tester);
    tester.view.physicalSize = const Size(960, 1700);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.it));
    await settle(tester);
    expect(inTile('Coffee machine', find.text('Spento')), findsOneWidget);
    await tap(tester, find.byTooltip('Aggiungi un dispositivo'));
    await tap(tester, find.text('Inserisci il codice a mano'));
    final wifi = find.text('È un nuovo dispositivo Wi-Fi');
    await tester.dragUntilVisible(
      wifi,
      find.byType(ListView).last,
      const Offset(0, -100),
    );
    await tap(tester, wifi);
    expect(find.byType(AddSmartDevicePage), findsOneWidget);
    expect(tester.takeException(), isNull);
    await closePage(tester);
  });

  testWidgets('adds a device by scanning its code', (tester) async {
    await openPage(tester);
    await tap(tester, find.byTooltip('Add a device'));
    final bloc = tester
        .element(find.byType(BarcodeScanner))
        .read<AddSmartDeviceBloc>();
    bloc.add(const AddSmartDeviceEvent.codeScanned('https://example.com'));
    await settle(tester);
    expect(find.byType(BarcodeScanner), findsOneWidget);
    bloc.add(const AddSmartDeviceEvent.codeScanned('MT:Y.K9042C00KA0648G00'));
    await settle(tester);
    expect(find.text('Code scanned'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    await tap(tester, find.text("It's a new Wi-Fi device"));
    expect(find.byType(TextField), findsNWidgets(3));
    await tester.enterText(find.byType(TextField).at(0), 'Desk');
    await tester.enterText(find.byType(TextField).at(1), 'home');
    await settle(tester);
    await tap(tester, find.widgetWithText(FilledButton, 'Add a device'));
    expect(
      server.requests.firstWhere((r) => r.contains('commission')),
      contains('MT:Y.K9042C00KA0648G00'),
    );
    expect(tile('Desk'), findsOneWidget);
    await closePage(tester);
  });

  testWidgets('leaves the add page when no longer an admin', (tester) async {
    await openPage(tester);
    await tap(tester, find.byTooltip('Add a device'));
    session.emit(authenticated(admin: false));
    await settle(tester);
    expect(find.byType(AddSmartDevicePage), findsNothing);
    expect(tester.takeException(), isNull);
    await closePage(tester);
  });
}
