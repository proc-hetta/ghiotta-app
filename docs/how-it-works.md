<img src="assets/logo.png" align="right" width="72" alt="">

# How it works

[← Documentation](README.md)

This page follows a phone from the first launch to everyday use. Each step links to the page with the details.

## The first launch

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
sequenceDiagram
    autonumber
    participant U as New user
    participant P as New phone
    participant S as ghiotta-server
    participant A as Admin's phone
    P->>P: May I use the local network? (Android 17+, iOS)
    S-->>P: mDNS: I am server X, at this address
    P->>P: Generate a random token for server X
    P->>S: GET /authorized-devices/self, with the token
    S-->>P: 401: never seen
    P->>U: Shows the token as a QR code
    U->>A: Asks an admin to scan it
    A->>S: POST /authorized-devices: token, name, admin or not
    S-->>A: 201
    loop every 5 seconds
        P->>S: GET /authorized-devices/self
    end
    S-->>P: 200: name, admin, enabled
    P->>U: Opens the dashboard
    P->>P: Remembers server X
```

1. **Permission.** Since Android 17 an app must ask before using the local network. Without it nothing works, so
   Ghiotta asks at once. See [Platforms](platforms.md#local-network-access).
2. **Discovery.** The server announces itself with mDNS, and the app builds its address from the announcement. See
   [Server discovery](discovery.md).
3. **Token.** The app invents a random token *for that server* and keeps it in the phone's secure storage. See
   [Tokens and security](tokens-and-security.md).
4. **Authorization.** The server doesn't know the token yet, so the app shows it as a QR code. An admin scans it from
   the Users tab of their app. See [Users](users.md).
5. **Session.** The app keeps asking, and opens the dashboard as soon as the server says yes. See
   [Session](session.md).

The very first admin can't be authorized by another one: the server's documentation explains how to register it.

## Every other launch

The server that last accepted the phone is remembered with its address. The app contacts it straight away, without
waiting for discovery. Discovery still runs: if the server moved to another address, the announcement corrects it.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
flowchart TD
    start(["App opened"]) --> rem{"A server is<br/>remembered?"}
    rem -->|yes| check["Ask it: do you accept my token?"]
    rem -->|no| search["Wait for discovery"]
    search --> check
    check -->|"yes, enabled"| dash["Dashboard"]
    check -->|"no"| qr["QR code, ask again every 5 s"]
    check -->|"no answer"| other["Searching page:<br/>retry every 5 s, and<br/>try another one announced"]
    qr --> check
    other --> check
    dash -->|"every 30 s"| check
```

## Using it

The dashboard has two tabs, three for admins.

| Tab | Everyone | Admins also |
|---|---|---|
| [Presets](presets.md) | apply one with a tap, see what it holds | create, update, rename, delete |
| [Devices](devices.md) | switch, dim, colour, move, set temperatures | add, rename, remove, set what happens after a power cut |
| [Users](users.md) | – | authorize phones, disable, delete, make admins |

Presets and devices are never polled. The server keeps one [event stream](live-updates.md) open and sends whatever
changes, so a lamp switched from a wall button, or by someone else's phone, changes here too.

## What happens when a lamp is switched

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
sequenceDiagram
    autonumber
    participant U as User
    participant W as Switch
    participant B as SmartDevicesBloc
    participant S as ghiotta-server
    participant L as Lamp
    U->>W: taps
    W->>B: switchRequested(on)
    B-->>W: moves at once
    B->>S: POST /devices/5:1/actions {"action":"on"}
    S->>L: Matter command
    S-->>B: 202: the lamp accepted it
    L-->>S: I am on
    S-->>B: event stream: device 5:1 is on
    B->>B: waits for the fade to end
    B-->>W: from now on shows the reported state
```

The switch moves before the lamp does, then goes back to showing what the lamp reports. If the command fails, the
switch returns to where the lamp really is and a message says so. The reasons behind the waiting are in
[Algorithms](algorithms.md#switching-a-device).

## When things change behind the app's back

| Event | What the app does |
|---|---|
| The app goes to the background | stops checks, discovery and the event stream; starts them again when shown |
| The server restarts | keeps the pages, shows "Connection lost, retrying…", reconnects by itself |
| The server's address changes | discovery announces the new one, and the app moves there |
| An admin disables or deletes this phone | the next request is refused, and the QR code comes back |
| This phone becomes an admin, or stops being one | noticed within 30 seconds; the Users tab appears or disappears |
| A newer server sends something unknown | it is ignored, the rest keeps working |
