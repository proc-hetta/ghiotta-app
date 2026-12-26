<img src="assets/logo.svg" align="right" width="72" alt="">

# Live updates

[← Documentation](README.md) · code: [lib/repos/devices.dart](../lib/repos/devices.dart),
[lib/models/device_event.dart](../lib/models/device_event.dart) · tests:
[test/repos/devices_test.dart](../test/repos/devices_test.dart)

Devices and presets come from a single stream of server-sent events, `GET /api/v1/devices/events`. `DevicesRepo` applies
each event to a `DeviceFeed`, which the blocs of the devices, presets and preset editor pages listen to. Nothing is
polled, and no page loads its own copy.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
flowchart LR
    s["ghiotta-server"] -->|"event stream"| r["DevicesRepo<br/>one connection"]
    r -->|DeviceFeed| a["SmartDevicesBloc"]
    r -->|DeviceFeed| b["PresetsBloc"]
    r -->|DeviceFeed| c["EditPresetBloc"]
    a & b & c -.-> q["ApiRepo<br/>commands: ordinary requests"]
    q -.-> s
```

Commands go the other way as ordinary requests, and **their result comes back with the stream**. After renaming a device
the app doesn't edit its list: the server sends the renamed device, to this phone and to all the others.

## Events

| Event | Effect on the feed |
|---|---|
| `snapshot` | replaces everything. The first of each connection; again if the client fell behind |
| `device` | replaces that device, with its full state, or adds it |
| `removed` | removes that device |
| `connection` | tells whether the server can reach the Matter devices at all |
| `preset` | replaces or adds that preset |
| `preset_removed` | removes that preset |
| anything else | ignored: it comes from a newer server |

Devices arrive complete, never as differences, so a lost or repeated event can't leave a wrong mixture. There is no
replay: a new connection begins with a snapshot.

## The connection

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
stateDiagram-v2
    [*] --> Idle
    Idle --> Connecting: first listener
    Connecting --> Following: snapshot
    Following --> Following: event
    Following --> Interrupted: closed, error,<br/>or 40 s of silence
    Connecting --> Interrupted: error
    Interrupted --> Connecting: after 5 s
    Following --> Paused: app hidden
    Interrupted --> Paused: app hidden
    Paused --> Connecting: app shown
    Following --> Idle: last listener gone
    Interrupted --> Idle: last listener gone
```

- **Only while needed.** It opens with the first listener, closes with the last, and pauses while the app is hidden.
- **Silence is a failure.** The server writes a comment every 15 seconds. After 40 seconds without a byte the connection
  is considered dead, as when the Wi-Fi drops without closing anything.
- **Interrupted keeps the data.** The lists stay, under the notice "Connection lost, retrying…". The next snapshot
  removes it.
- **The feed is emptied when nobody listens.** The next listener may belong to another server.
- **401 and 403** reach the session like those of any request, and may end it.

Two different notices exist:

| Notice | Field | Meaning |
|---|---|---|
| Connection lost, retrying… | `isInterrupted` | the phone can't reach the server |
| The server can't reach the devices right now | `isMatterConnected` | the server is there, its Matter controller isn't |

The parser is described in [Algorithms](algorithms.md#reading-the-event-stream).
