<img src="assets/logo.png" align="right" width="72" alt="">

# Development

[← Documentation](README.md)

## Setup

You need Git, and Flutter in the version written in [.fvmrc](../.fvmrc). With [FVM](https://fvm.app):

```sh
fvm install
fvm flutter pub get
fvm dart run build_runner build
fvm flutter run
```

Android needs the SDK 37 and a JDK 21 or later; iOS needs a Mac with Xcode. Without FVM, drop `fvm` from the commands.

To use the app you need a [ghiotta-server](https://github.com/proc-hetta/ghiotta-server) on the same network, announcing
itself. Its documentation explains how to run one with simulated Matter devices. On Windows and macOS the server doesn't
announce itself, so run it on Linux, or announce `_ghiotta._tcp` by other means, with the TXT keys in
[Server discovery](discovery.md#from-an-announcement-to-a-url). Emulators often don't receive mDNS: use a real phone.

## Code generation

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
flowchart LR
    m["models, states, events"] -->|freezed| f[".freezed.dart"]
    m -->|json_serializable| g[".g.dart"]
    a["ApiClient"] -->|retrofit| g
    r["pages, AppRouter"] -->|auto_route| gr[".gr.dart"]
    j["i18n/*.i18n.json"] -->|slang| s["strings.g.dart"]
```

The result isn't in Git. Run `dart run build_runner build` after a clone, after changing branch, and after touching
anything on the left. An error such as "`_$Something` isn't defined" means that it is needed.

## Checks

The same that CI runs at each push:

```sh
dart format lib test
flutter analyze
flutter test
```

`dart format` is checked before the code is generated; run locally it may also touch generated files, which doesn't
matter.

## Conventions

- One handler per event, and no event added from a handler: see
  [Architecture](architecture.md#how-blocs-are-written).
- Comments say *why*, in one or two lines. No comment on what the code already says.
- Models mirror the API's names. Texts for the user speak their language.
- Texts go in **both** JSON files.
- Secrets never go in states, nor in events that can be printed.
- A dialog or sheet with admin actions contains an `AdminLossListener`.
- Strict analysis: `strict-casts`, `strict-inference`, `strict-raw-types`, and no `Future` forgotten.

## Tests

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
flowchart TD
    subgraph t["test/"]
        repos["repos/<br/>tokens, stream, discovery,<br/>permission"]
        blocs["blocs/<br/>session, switching, races"]
        pages["pages/<br/>whole app, a tap at a time"]
        w["widgets/<br/>colours"]
    end
    fs["FakeDevicesServer<br/>an HttpClientAdapter"]
    h["helpers.dart"]
    pages --> fs & h
    blocs --> fs & h
    repos --> fs & h
```

- **The HTTP adapter is replaced, not the requests.** Tests go through the real client, interceptors and JSON, up to where
  the socket would be. Only what needs a phone is faked: discovery, permission, storage.
- `FakeDevicesServer` keeps devices and presets, sends events, and can be told to fail or stay silent.
- `pumpApp` opens the app with a given session. `hideApp` and `showApp` go through the real lifecycle states.
- Delays are parameters of the blocs and repositories, so tests don't wait 30 seconds.
- **Wait for a condition, not for some milliseconds.** The few unreliable tests there have been were all of that kind.

What tests can't tell, to be tried on a phone: mDNS, permissions, the camera, the secure storage, a real certificate,
coming back from the background.

## Where to start from

[Architecture](architecture.md#where-to-make-a-change) lists the files to touch for each kind of change, with a complete
example.

## This documentation

It describes the code as it is. When a behaviour changes, change its page in the same commit. Diagrams are
[Mermaid](https://mermaid.js.org), which GitHub draws by itself; see [Design](design.md#diagrams-in-these-pages) for
their colours.
