<p align="center"><img src="docs/assets/logo.png" width="128" alt=""></p>
<h1 align="center">Ghiotta</h1>
<p align="center">Your home's devices, on your phone. No account, no cloud.</p>
<p align="center">
  <a href="docs/README.md">Documentation</a> ·
  <a href="#install">Install</a> ·
  <a href="#development">Development</a> ·
  <a href="https://github.com/proc-hetta/ghiotta-server">Server</a>
</p>

Ghiotta is the Android and iOS app of [ghiotta-server](https://github.com/proc-hetta/ghiotta-server), which controls
Matter devices from inside the home. The app finds the server on the local network and talks to nothing else.

## What it does

- **Devices**: lights, switches, plugs, blinds, thermostats, air conditioners, fans and sensors, always up to date, even
  when someone else changes them.
- **Presets**: save some devices as they are now, and bring them back with a tap.
- **Adding devices**: scan the Matter QR code, or type the number.
- **Users**: admins decide which phones may connect, and who else is an admin.
- English and Italian, light and dark theme.

## How it connects

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
sequenceDiagram
    participant U as New phone
    participant S as ghiotta-server
    participant A as Admin's phone
    S-->>U: announces itself on the network (mDNS)
    U->>U: creates a token, shows it as a QR code
    A->>U: scans it
    A->>S: accepts that token
    U->>S: connects
```

There is no address to type and no password. Each server gets a token of its own, kept in the phone's Keystore or
Keychain. [How it works](docs/how-it-works.md) tells the whole story, and
[Tokens and security](docs/tokens-and-security.md) the details.

## Install

You need a running [ghiotta-server](https://github.com/proc-hetta/ghiotta-server) that announces itself, and a phone on
the same network.

1. **Android** (7.0 or later): download the APK from the [releases](https://github.com/proc-hetta/ghiotta-app/releases)
   and open it. **iOS** (15 or later) has no releases: build it from source, on a Mac.
2. Open the app and allow it to use the local network.
3. Show the QR code to an admin, who opens *Users*, taps **+** and scans it. The first admin of a new server is
   registered [on the server](https://github.com/proc-hetta/ghiotta-server/blob/master/docs/getting-started.md).

If it keeps searching, see [Troubleshooting](docs/troubleshooting.md).

## Development

The Flutter version is in [.fvmrc](.fvmrc). With [FVM](https://fvm.app):

```sh
fvm install
fvm flutter pub get
fvm dart run build_runner build   # models, routes, translations: not in Git
fvm flutter run
```

Generate the code again after changing models, bloc events or states, routes, API methods or texts. These are the checks
that CI runs at each push:

```sh
fvm dart format lib test
fvm flutter analyze
fvm flutter test
```

| Folder | Holds |
|---|---|
| `lib/repos` | network, discovery, permissions, app lifecycle |
| `lib/blocs` | the logic: session, devices, presets, users |
| `lib/pages`, `lib/widgets` | the interface |
| `lib/models` | the API's types |
| `lib/i18n` | the texts, in English and Italian |
| `assets/ca` | the certificate authority of the home server, which the app trusts |
| `test` | tests of the above, with a fake server |
| `docs` | the documentation |

[Where to make a change](docs/architecture.md#where-to-make-a-change) lists the files for each task; conventions and tests
are in [Development](docs/development.md).

## Releasing

```sh
git tag v1.2.0+7
git push origin v1.2.0+7
```

GitHub Actions tests the app, builds and signs the APK, and publishes it. Version numbers, the signing key and local
builds are explained in [Releasing](docs/releasing.md).

## Documentation

| Start here | For |
|---|---|
| [How it works](docs/how-it-works.md) | the whole picture |
| [Architecture](docs/architecture.md) | finding your way in the code |
| [Discovery](docs/discovery.md), [Session](docs/session.md), [Tokens](docs/tokens-and-security.md) | how a phone connects |
| [Data model and API](docs/data-model.md) | endpoints, types, what is stored on the phone |
| [Gotchas](docs/gotchas.md), [Decisions](docs/decisions.md) | why the code is the way it is |
| [All the pages](docs/README.md) | everything else |
