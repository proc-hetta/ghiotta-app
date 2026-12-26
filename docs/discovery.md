<img src="assets/logo.svg" align="right" width="72" alt="">

# Server discovery

[← Documentation](README.md) · code: [lib/repos/discovery.dart](../lib/repos/discovery.dart) · tests:
[test/repos/discovery_test.dart](../test/repos/discovery_test.dart)

The app never asks for an address. The server announces a DNS-SD service over mDNS, and `DiscoveryRepo` turns each
announcement into a URL. It only *reports* what is on the network: which server to use, and whether to trust it, is up
to the [session](session.md#which-server).

## From an announcement to a URL

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
sequenceDiagram
    autonumber
    participant S as Server (Avahi)
    participant O as Phone's system
    participant R as DiscoveryRepo
    participant B as SessionBloc
    R->>O: look for _ghiotta._tcp
    O->>S: multicast query
    S-->>O: "Ghiotta" offers it
    O-->>R: found
    R->>O: resolve "Ghiotta"
    O-->>R: resolved: addresses, port, TXT
    R->>R: build the URL
    R-->>B: servers: id, name, version, url
```

The TXT record completes the address:

| Key | Needed | Use |
|---|---|---|
| `id` | yes | identifies the server for good, whatever its address. Without it the service is skipped |
| `host` | no | the host to connect to, instead of the resolved address. Needed for HTTPS, see below |
| `scheme` | no | `http` (default) or `https`. Anything else is skipped |
| `version` | no | the server's version. Read, but not used yet |

The server also announces `api`; the app doesn't read it, since its models only match `/api/v1`.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
flowchart TD
    res(["Service resolved"]) --> id{"TXT id?"}
    id -->|no| skip["Skipped, with a warning"]
    id -->|yes| host{"TXT host?"}
    host -->|yes| h1["Use it"]
    host -->|no| v4{"An IPv4 address?"}
    v4 -->|yes| h2["Use the first IPv4"]
    v4 -->|no| v6{"Any address?"}
    v6 -->|yes| h3["Use the first"]
    v6 -->|no| skip
    h1 & h2 & h3 --> sch{"scheme is<br/>http or https?"}
    sch -->|no| skip
    sch -->|yes| url["scheme://host:port"]
```

- **`host` wins** because a TLS certificate is issued for a name. An address would never match it.
- **IPv4 is preferred** because the IPv6 addresses found this way may be link-local, which need an interface to be of
  any use.

## When it runs

Discovery runs only while **the app is on screen** *and* **the local network may be used**. Started without the
permission it would find nothing, and not start again once allowed.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
stateDiagram-v2
    [*] --> Stopped
    Stopped --> Running: visible and access granted
    Running --> Stopped: app hidden
    Running --> Waiting: discovery failed
    Waiting --> Running: after 5 s
    Waiting --> Stopped: app hidden
```

- **Each start uses a new discovery.** One that was stopped can't be started again.
- **Starts and stops are queued.** They are asynchronous on the platform side, and hiding and showing the app quickly
  would otherwise interleave them.
- **The list isn't emptied on a restart.** The servers published before stay until something else is found, so coming
  back to the app doesn't look like the server vanished.
- **Errors about one service don't restart it.** The plugin reports both kinds as a `PlatformException`; those about a
  single service have no details.

## Changes

Servers are kept by service name. When one is resolved again with another address, its entry is replaced, and the
session notices that the URL is different. When one disappears it leaves the list, but **the session ignores that**: mDNS
goodbyes are lost, and arrive when the server is still perfectly reachable. Whether it answers is what counts.

## On the server's side

The server publishes through the host's Avahi, on Linux only. What matters to the app:

| Variable | For the app |
|---|---|
| `GHIOTTA_SERVER_ID` | the `id`. With a new one phones see a new server, once the old address no longer answers: new token, to be authorized again |
| `GHIOTTA_MDNS_PORT` | the port the *app* must use: the reverse proxy's, if there is one |
| `GHIOTTA_MDNS_SCHEME` | `https` behind Traefik |
| `GHIOTTA_MDNS_HOST` | the name on the certificate. **Always set it with `https`** |

To see what is announced from a computer on the same network:

```sh
avahi-browse --resolve --terminate _ghiotta._tcp   # Linux
dns-sd -L Ghiotta _ghiotta._tcp                    # macOS
```
