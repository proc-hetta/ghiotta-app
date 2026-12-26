<img src="assets/logo.svg" align="right" width="72" alt="">

# Architecture

[← Documentation](README.md) · code: [lib/main.dart](../lib/main.dart), [lib/app.dart](../lib/app.dart)

- [Layers](#layers) and [folders](#folders)
- [Startup](#startup), [who lives how long](#who-lives-how-long)
- [Where to make a change](#where-to-make-a-change): [by screen](#screen-by-screen), [by task](#task-by-task),
  [an example](#an-example-a-new-control), [what must stay true](#what-must-stay-true),
  [which tests](#which-tests-to-run)
- [How blocs are written](#how-blocs-are-written), [errors](#errors), [logs](#logs)

## Layers

Pages and widgets show states and send events. Blocs hold the logic. Repositories own everything outside the app: the
network, the phone's storage, permissions and lifecycle. Dependencies only point downwards.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
flowchart TD
    subgraph ui["Pages and widgets"]
        pages["pages/"]
        widgets["widgets/"]
    end
    subgraph logic["Blocs"]
        session["SessionBloc<br/>(whole app)"]
        page["one per page:<br/>SmartDevices, Presets, EditPreset,<br/>AuthorizedDevices, AddSmartDevice,<br/>AddAuthorizedDevice"]
    end
    subgraph data["Repositories"]
        devices["DevicesRepo<br/>event stream"]
        disc["DiscoveryRepo<br/>mDNS"]
        api["ApiRepo<br/>requests"]
        store["ServerStore<br/>remembered server, pins"]
        tok["TokenStore<br/>tokens"]
        net["LocalNetworkRepo<br/>permission"]
        vis["AppVisibility<br/>on screen or not"]
    end
    ui -->|events| logic
    logic -->|states| ui
    session --> api & store & disc & net & vis
    api --> tok
    page --> api & devices
    devices --> api & vis
    disc --> net & vis
```

Two pages also read a repository directly, for something that isn't a state: the QR code page reads the token from
`ApiRepo`, and the searching page opens the settings through `LocalNetworkRepo`.

There is no "domain" layer and no interface with a single implementation: tests replace the HTTP adapter, or fake a
repository.

## Folders

| Folder | Holds |
|---|---|
| [lib/repos](../lib/repos) | `ApiRepo` and its list of endpoints `ApiClient`, `ServerStore`, `TokenStore`, `DiscoveryRepo`, `DevicesRepo`, `LocalNetworkRepo`, `AppVisibility` |
| [lib/blocs](../lib/blocs) | one file per bloc, with its events and states |
| [lib/pages](../lib/pages) | one file per route; the tabs are in `dashboard/` |
| [lib/widgets](../lib/widgets) | sheets, dialogs, controls, the QR scanner, colour conversions |
| [lib/models](../lib/models) | the API's types, exported together by `models.dart` |
| [lib/i18n](../lib/i18n) | the texts, one JSON file per language |
| [assets/ca](../assets/ca) | the certificate authority the app trusts, see [Tokens and security](tokens-and-security.md#the-certificate-authority) |
| [test](../test) | mirrors `lib`, plus a fake server |

Files ending in `.g.dart`, `.freezed.dart` and `.gr.dart` are generated and not in Git: see
[Development](development.md#code-generation).

## Startup

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
sequenceDiagram
    autonumber
    participant M as main()
    participant F as Flutter
    participant P as Providers
    participant S as SessionBloc
    M->>F: binding, device language, portrait only
    M->>M: create the logger (off in releases)
    M->>M: trust the Prochetta CA
    M->>M: load the preferences
    M->>F: runApp
    F->>P: create the providers
    P->>S: created at once, the only one not lazy
    S->>P: reads ApiRepo, created with the server<br/>that ServerStore remembers
    S->>P: reads DiscoveryRepo, which needs LocalNetworkRepo:<br/>the permission is asked
    S->>S: first check: waits for the permission
    P-->>S: access granted: discovery begins, and so does the check
```

Providers are lazy: a repository is created when first read. `SessionBloc` is the exception, so that the permission,
discovery and the first check start with the app rather than with the first page that needs them.

The certificate and the preferences are loaded *before* `runApp`. If either fails, the app doesn't start; the
certificate is part of the package and a test loads it.

## Who lives how long

| Object | Created | Ends |
|---|---|---|
| Repositories, `SessionBloc` | at startup | with the app |
| `PresetsBloc`, `SmartDevicesBloc`, `AuthorizedDevicesBloc` | when their tab is first opened | with the dashboard, i.e. with the session, or when the role changes |
| `EditPresetBloc`, `AddSmartDeviceBloc`, `AddAuthorizedDeviceBloc` | with their page | with their page |
| The event stream | when the first bloc listens to `DevicesRepo.feed` | when the last one stops, or the app is hidden |

Tabs are kept alive once opened. Sheets don't create blocs: they receive the bloc of the page below.

## Where to make a change

Start from the kind of change. If two answers seem right, take the lower layer: what a repository solves, no page has to
know.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
flowchart TD
    q(["What changes?"]) --> a{"Only how it looks<br/>or what it says?"}
    a -->|yes| w["pages/, widgets/, i18n/"]
    a -->|no| b{"The shape of what<br/>the server sends or gets?"}
    b -->|yes| m["models/, and<br/>repos/api_client.dart"]
    b -->|no| c{"When something is asked,<br/>and what to do with the answer?"}
    c -->|yes| bl["blocs/"]
    c -->|no| d{"How the app reaches the network,<br/>the storage or the system?"}
    d -->|yes| r["repos/"]
    d -->|no| n["android/, ios/,<br/>.github/"]
```

### Screen by screen

To change something you see, find its row.

| On screen | Page | Logic | Parts |
|---|---|---|---|
| Searching | [connecting.dart](../lib/pages/connecting.dart) | [session.dart](../lib/blocs/session.dart) | |
| Local network access needed | [network_denied.dart](../lib/pages/network_denied.dart) | [session.dart](../lib/blocs/session.dart), [local_network.dart](../lib/repos/local_network.dart) | |
| QR code | [unauthorized.dart](../lib/pages/unauthorized.dart) | [session.dart](../lib/blocs/session.dart), the token from [api.dart](../lib/repos/api.dart) | |
| Tabs | [dashboard_wrapper.dart](../lib/pages/dashboard/dashboard_wrapper.dart) | role from [session.dart](../lib/blocs/session.dart) | |
| Presets | [presets.dart](../lib/pages/dashboard/presets.dart) | [presets.dart](../lib/blocs/presets.dart) | [feed_list](../lib/widgets/feed_list.dart), [preset_description](../lib/widgets/preset_description.dart) (circle, words) |
| A preset's sheet | [preset_sheet.dart](../lib/widgets/preset_sheet.dart) | the same bloc | [sheet_tiles](../lib/widgets/sheet_tiles.dart), [rename_dialog](../lib/widgets/rename_dialog.dart), [confirm_dialog](../lib/widgets/confirm_dialog.dart) |
| New preset, Update | [edit_preset.dart](../lib/pages/edit_preset.dart) | [edit_preset.dart](../lib/blocs/edit_preset.dart) | |
| Devices | [smart_devices.dart](../lib/pages/dashboard/smart_devices.dart) | [smart_devices.dart](../lib/blocs/smart_devices.dart) | [feed_list](../lib/widgets/feed_list.dart), [smart_device_avatar](../lib/widgets/smart_device_avatar.dart) (circle), [smart_device_description](../lib/widgets/smart_device_description.dart) (icon, words) |
| A device's sheet | [smart_device_sheet.dart](../lib/widgets/smart_device_sheet.dart) | the same bloc | [smart_device_controls](../lib/widgets/smart_device_controls) (every slider, chip and button, grouped: light, cover, climate, other) |
| Add a device | [add_smart_device.dart](../lib/pages/add_smart_device.dart) | [add_smart_device.dart](../lib/blocs/add_smart_device.dart) | [qr_scan_view](../lib/widgets/qr_scan_view.dart) |
| Users | [authorized_devices.dart](../lib/pages/dashboard/authorized_devices.dart) | [authorized_devices.dart](../lib/blocs/authorized_devices.dart) | |
| A user's sheet | [authorized_device_sheet.dart](../lib/widgets/authorized_device_sheet.dart) | the same bloc | the same tiles and dialogs as the others |
| Add a user | [add_authorized_device.dart](../lib/pages/add_authorized_device.dart) | [add_authorized_device.dart](../lib/blocs/add_authorized_device.dart) | [qr_scan_view](../lib/widgets/qr_scan_view.dart) |

All the texts are in [lib/i18n](../lib/i18n). To go from a sentence on screen to its code, look for the sentence in
`en.i18n.json`, then for its key in `lib`.

### Task by task

**Devices**

| To… | Change |
|---|---|
| add a control | [the example below](#an-example-a-new-control) |
| add a reading, such as air quality | the field in `DeviceState`; its words in `_readings` of `smart_device_description.dart`; icon and name there too, if a sensor may have nothing else |
| add a kind of device | `DeviceKind`; `icon` and `kindName` in `smart_device_description.dart`, and `status` if it has words of its own; `hasSavableState` in `blocs/edit_preset.dart` |
| let presets save something new | `PresetState`; `applyTo` and `status` in `preset_description.dart`; `hasSavableState` |
| change how switching waits | `_settle`, `_fadeOf` and `reportTimeout` in `blocs/smart_devices.dart` |
| change how a slider behaves | `ValueSlider`; its limits, step and tolerance are where it is used, in `widgets/smart_device_controls/` |
| change the order of the list | `compareDevices` in `models/device_state.dart` |
| change the fade given to new lamps | `fadeSeconds` in `blocs/add_smart_device.dart` |

**Connecting**

| To… | Change |
|---|---|
| read another key of the announcement | `_toServer` and `DiscoveredServer` in `repos/discovery.dart` |
| look for another service | `serviceType` there, **and** `NSBonjourServices` in `ios/Runner/Info.plist` |
| choose the server differently | `blocs/choose_server.dart`; if it is about trust, `isTrusted` in `repos/server_store.dart` |
| check more or less often | `retryDelay`, `refreshDelay`, `checkTimeout`: defaults of `SessionBloc` |
| change how tokens are named or stored | `repos/token_store.dart`. Phones already authorized have the old names |
| change how the token is sent, or what a refusal does | `_authorize` and `_reportRejection` in `repos/api.dart` |
| remember something else | the JSON in `repos/server_store.dart`; [which storage, and which shape](data-model.md#why-two-storages). Nothing migrates the old values: see [Data model](data-model.md#preferences) |
| trust another authority | the file in `assets/ca`, `trustCertificateAuthority` in `main.dart` |
| add a state to the session | `SessionState`; the switch in `root_wrapper.dart` won't compile until it has a page |
| react to a new event of the stream | `DeviceEvent`, then `_apply` in `repos/devices.dart`, which won't compile without it; `DeviceFeed` if there is something new to keep |

**App**

| To… | Change |
|---|---|
| call another endpoint | a method in `repos/api_client.dart`, its models, a handler in the bloc that needs it |
| give a request more time | `options` with a `receiveTimeout`, as `commission` has. The general limits are in `app.dart` |
| add a page | the page with `@RoutePage()`, its entry in `router.dart`, its bloc created in its `build` |
| add a tab | the same, plus `routes` and `destinations` in `dashboard_wrapper.dart`, in the same order |
| reserve something to admins | hide it with `session.state.isAdmin`; put `AdminLossListener` in the page or sheet. The server must refuse it as well |
| change a text | both files in `lib/i18n` |
| add a language | `lib/i18n/<code>.i18n.json`; on iOS `CFBundleLocalizations` and `<code>.lproj` |
| change the colours | the two seeds in `app.dart` |
| change icon or splash screen | [the files in Design](design.md#icon-and-splash-screen) |
| ask for a permission | `AndroidManifest.xml`; `Info.plist` and both `InfoPlist.strings`; a repository if the app must know the answer |
| log something | read `Talker` from the context, or get it in the constructor as repositories do. Never tokens or codes |
| change version, signing or CI | [Releasing](releasing.md) |

After changing models, states, events, routes, `ApiClient` or texts, [generate the code](development.md#code-generation).

### What the compiler tells, and what it doesn't

Sealed classes and enums are read with exhaustive `switch`es, so a new case stops the build where it must be handled.
Not everywhere:

| Added | The build stops at | Nobody warns about |
|---|---|---|
| a `SessionState` | `root_wrapper.dart` | |
| a `DeviceEvent` | `_apply` in `repos/devices.dart` | |
| a `DeviceKind` | icon, name, `hasSavableState` | `status`: the device shows no state |
| a `DeviceColor` | `light_color.dart` | the colour sliders |
| a text in `en.i18n.json` only | the Italian class in `strings_it.g.dart`, once generated | |
| an `ActionKind` | | its control: it is never shown |
| a field in `PresetState` | | `applyTo` in `preset_description.dart`: the sheet doesn't show it |

### An example: a new control

Suppose the server learns to send a vacuum cleaner back to its dock, with the action `{"action": "dock"}`.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
flowchart LR
    a["1. ActionKind<br/>the device can do it"] --> b["2. DeviceAction<br/>what is sent"]
    b --> c["3. Texts<br/>en and it"]
    c --> d["4. OtherControls<br/>the button"]
    d --> e["5. Generate<br/>the code"]
    e --> f["6. Test"]
```

1. In [action_kind.dart](../lib/models/action_kind.dart) add `dock` to the enum. The name in snake case is what the
   server lists in `actions`.
2. In [device_action.dart](../lib/models/device_action.dart) add the body of the request:

   ```dart
   const factory DeviceAction.dock() = DockAction;
   ```

3. In both files of `lib/i18n`, under `smartDevices`: `"dock": "Go to the dock"` and `"dock": "Torna alla base"`.
4. In the group it belongs to, here [other.dart](../lib/widgets/smart_device_controls/other.dart), among the others:

   ```dart
   if (device.can(.dock))
     ListTile(
       leading: const Icon(Icons.home_outlined),
       title: Text(t.dock),
       onTap: () => act(const .dock()),
     ),
   ```

5. `dart run build_runner build`
6. In [smart_devices_test.dart](../test/pages/smart_devices_test.dart), beside the test of `identify`:

   ```dart
   testWidgets('sends to the dock', (tester) async {
     await openSheet(tester, 'vacuum', ['dock'], {});
     await tap(tester, find.text('Go to the dock'));
     expect(
       server.requests.last,
       'POST /devices/1:1/actions {"action":"dock"}',
     );
     await closePage(tester);
   });
   ```

**There is nothing to do in the bloc or in the repositories.** `actionRequested` carries any action, failures are already
shown, and the new state comes back with the stream. It works even before the app knows the kind `vacuum`: the device is
called "Device" and has its button. Giving it an icon and a name is a separate change.

### What must stay true

Changes that break one of these usually work at first, and fail later on someone's phone.

| Rule | Where it is kept | If broken |
|---|---|---|
| Tokens, pairing codes and passwords are never in a state, nor in an event that can be printed | blocs of the two "add" pages, `ApiRepo` | they end up in the logs |
| A token only goes to its own server | `_authorize` and `setServer` in `ApiRepo`, `TokenStore.keyOf` | anyone on the network can collect it |
| Only a refusal by the server ends a session | `_connect` | pages close when the Wi-Fi hesitates |
| The check isn't in `rejectionStream` | `selfPath` | checks chase each other without end |
| Whatever uses the network stops when the app is hidden | `AppVisibility` | errors and wasted battery |
| Lists change only through the feed | the blocs of devices and presets | phones disagree |
| One command at a time to a device being switched | `_busy` | some lamps lose their brightness |
| What the app doesn't know is ignored | [the models](data-model.md#tolerance-to-newer-servers) | updating the server breaks the phones |
| After an `await`, look whether the result still counts | `emit.isDone`, `isClosed`, `mounted`, the counters | errors when a page is closed early |

### Which tests to run

| Changed | Tests |
|---|---|
| `repos/…` | the file with the same name in [test/repos](../test/repos) |
| `app.dart` | [app_test.dart](../test/app_test.dart), which starts the whole app |
| `blocs/choose_server.dart` | [choose_server_test.dart](../test/blocs/choose_server_test.dart) |
| `blocs/session.dart` | [session_test.dart](../test/blocs/session_test.dart), [root_wrapper_test.dart](../test/pages/root_wrapper_test.dart) |
| devices, adding devices | [blocs/smart_devices_test.dart](../test/blocs/smart_devices_test.dart), [pages/smart_devices_test.dart](../test/pages/smart_devices_test.dart) |
| presets | [presets_test.dart](../test/pages/presets_test.dart) |
| users | [blocs/authorized_devices_test.dart](../test/blocs/authorized_devices_test.dart), [pages/authorized_devices_test.dart](../test/pages/authorized_devices_test.dart) |
| QR code, scanner | [unauthorized_test.dart](../test/pages/unauthorized_test.dart) |
| colours | [light_color_test.dart](../test/widgets/light_color_test.dart) |

Then all of them, since pages share widgets.

## How blocs are written

- **One handler per event.** What two handlers share is a private method that takes the `Emitter`.
- **Handlers never add events.** Events come from the UI, from streams, from timers, or from the constructor for the
  first load.
- **Concurrency is explicit.** Handlers of a bloc run concurrently by default. Each event that needs something else
  says so:

| Transformer | Used for | Why |
|---|---|---|
| `restartable()` | session checks, loading users | only the latest matters |
| `sequential()` | changing and deleting users | changes must not overlap |
| `droppable()` | adding a device or a user | a second tap must not send it twice. The preset editor has a flag, `isSaving`, for the same reason |

  A transformer only covers events of one type. Where several types compete, a counter decides whose result counts: see
  [Algorithms](algorithms.md#the-last-one-wins).

- **States hold no secrets.** Every state change is logged in debug builds. Tokens and pairing codes stay in private
  fields, and the events that carry them have no generated `toString`.
- **Outcomes are never equal.** `SmartDeviceFailure` and `PresetOutcome` deliberately have no `==`, so that the same
  failure twice in a row is shown twice.

## Errors

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
flowchart LR
    req["Request fails"] --> dio["ApiRepo's logger<br/>writes it down"]
    req --> rej{"401 or 403?"}
    rej -->|yes| stream["rejectionStream"] --> sess["SessionBloc<br/>checks again"]
    req --> bloc["Bloc catches it,<br/>keeps the error object<br/>in its state"]
    bloc --> widget["The widget turns it<br/>into words, by status"]
```

Blocs never contain texts: they keep the error, and widgets translate it. Failures of requests are logged once, by the
HTTP logger; `ErrorReporting.report` logs only the others, which would be bugs.

Where a message appears depends on what is open. A sheet covers the messages at the bottom of the page, so while a
sheet is open it shows the error itself.

## Logs

[Talker](https://pub.dev/packages/talker) collects requests, bloc events and states, navigation, and what discovery
finds. It is **off in release builds**: logs tell what happens at home. In debug builds the `Authorization` header is
hidden and bodies are not printed, since they may hold tokens, Wi-Fi passwords or pairing codes.
