<img src="assets/logo.png" align="right" width="72" alt="">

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

The repository also contains the folders Flutter creates for the web and the desktop. The app isn't meant for them.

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
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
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
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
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
