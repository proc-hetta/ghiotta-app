<img src="assets/logo.svg" align="right" width="72" alt="">

# Platforms

[← Documentation](README.md) · code: [AndroidManifest.xml](../android/app/src/main/AndroidManifest.xml),
[build.gradle.kts](../android/app/build.gradle.kts), [Info.plist](../ios/Runner/Info.plist),
[lib/repos/local_network.dart](../lib/repos/local_network.dart),
[lib/repos/app_visibility.dart](../lib/repos/app_visibility.dart)

| | Android | iOS |
|---|---|---|
| Id | `best.prochetta.ghiotta` | `best.prochetta.ghiotta` |
| Built against | SDK 37 (Android 17) | from iOS 15 |
| Orientation | portrait | portrait (an iPad may still rotate the launch screen) |
| Released | signed APK on GitHub | not released: only built from source |

## Permissions

| Permission | Why | Asked |
|---|---|---|
| Local network | to find and reach the server | at startup |
| Camera | to scan QR codes | when a scanner is first opened |

The camera plugin would also ask for the microphone and the storage, to record videos. The Android manifest removes
them. A denied camera doesn't prevent adding a device: the code can be typed.

## Local network access

Since Android 17 (SDK 37) an app needs `ACCESS_LOCAL_NETWORK`. Without it nothing reports an error: connections time out
and mDNS finds nothing. iOS has a similar rule but **doesn't tell the app the answer**.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
flowchart TD
    a(["Startup"]) --> os{"Android with<br/>SDK 37 or later?"}
    os -->|no| yes["Access assumed"]
    os -->|yes| ask["Ask"]
    ask -->|allowed| ok["true: checks and discovery start"]
    ask -->|denied| no["false: NetworkDenied page"]
    ask -->|"the request itself fails"| yes
    no -->|"Allow"| again{"Will the system<br/>still ask?"}
    again -->|yes| ask
    again -->|no| set["Open the settings"]
    set -->|"back in the app"| re["Read it again"]
    re --> ok & no
    yes --> ios{"iOS, nothing found<br/>after 10 s?"}
    ios -->|yes| hint["Hint, with a button<br/>to the settings"]
```

- `LocalNetworkRepo.accessStream` is `null` until the user answers, and nothing starts meanwhile.
- On older versions the library answers "denied", because the permission doesn't exist there. So the version is read
  first.
- Someone who refuses *just now* isn't sent to the settings; only the next tap on "Allow" goes there.

## In the background

Android cuts the network of apps in the background, and iOS suspends them. A connection left open would only fail later.
`AppVisibility` tells everybody at once:

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
sequenceDiagram
    participant O as System
    participant V as AppVisibility
    participant S as SessionBloc
    participant D as DiscoveryRepo
    participant E as DevicesRepo
    O->>V: hidden
    V-->>S: cancel the timer, drop the check
    V-->>D: stop
    V-->>E: close the stream
    O->>V: shown
    V-->>S: check now
    V-->>D: start a new discovery
    V-->>E: reconnect, if anyone listens
```

It listens to `onHide` and `onShow`, not `onPause`: a permission dialog or the notification shade makes the app
*inactive*, not hidden, and must not interrupt anything. It also listens to `onResume`, because an app that comes back
after being detached gets no `onShow`.

There are no notifications and no background work.

## Network rules

| | Android | iOS |
|---|---|---|
| Plain `http` on the local network | allowed: the rule against it doesn't apply to Dart's sockets | the same; `NSAllowsLocalNetworking` declares it |
| Authorities installed by the user | ignored by Dart | ignored by Dart |
| mDNS | the system's service | needs `_ghiotta._tcp` in `NSBonjourServices` |

## Backups

A token stands for *this* phone, and must not appear on another one.

- **Android**: `allowBackup="false"`, and [data_extraction_rules.xml](../android/app/src/main/res/xml/data_extraction_rules.xml)
  excludes everything. Since Android 12 the first alone still lets a new phone copy the data.
- **iOS**: the Keychain items are marked `first_unlock_this_device`, which keeps them out of other devices.

After changing phone, the new one shows its own QR code. The old one should be deleted from the users.

On iOS the Keychain survives uninstalling the app, while the preferences don't: the app forgets the server, finds it
again, and the token is still valid. On Android uninstalling removes everything.
