<p align="center"><img src="assets/banner.png" alt="Ghiotta, the app: technical documentation"></p>

Ghiotta is the Android and iOS app of [ghiotta-server](https://github.com/proc-hetta/ghiotta-server). It switches and
adjusts the smart devices at home, applies presets, and lets admins manage devices, presets and the phones that may
connect. There is no account, no cloud and no address to type: the app finds the server on the local network, shows a
QR code, and an admin lets it in.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
flowchart LR
    subgraph phone["Phone"]
        store[("Keystore / Keychain<br/>one token per server")]
        app["<b>Ghiotta</b><br/>Flutter · BLoC"]
    end
    subgraph home["Home network"]
        tr["Traefik<br/>HTTPS"]
        gs["<b>ghiotta-server</b><br/>/api/v1"]
        mjs["matterjs-server"]
        dev["Matter devices"]
    end
    app <-->|"REST + event stream<br/>Bearer token"| tr
    app <-.-|"mDNS announcement<br/>_ghiotta._tcp"| gs
    tr <--> gs
    gs <--> mjs
    mjs <--> dev
    store --- app
```

## Contents

**How it works**

| Page | What you'll find |
|---|---|
| [How it works](how-it-works.md) | The whole journey, from the first launch to a lamp switching on |
| [Architecture](architecture.md) | Layers and startup, and **where to make each kind of change**, with an example |
| [Navigation](navigation.md) | Routes, tabs, and what closes by itself when rights are lost |

**Connecting**

| Page | What you'll find |
|---|---|
| [Server discovery](discovery.md) | mDNS, how an address is built, when discovery runs, how it recovers |
| [Session](session.md) | The session's states, which server is chosen, checks and timers |
| [Tokens and security](tokens-and-security.md) | How a token is created, chosen, sent and refused; HTTPS pinning; the CA; known limits |
| [Live updates](live-updates.md) | The event stream that keeps every page current |

**Features**

| Page | What you'll find |
|---|---|
| [Devices](devices.md) | The list, the controls of each kind, renaming and removing |
| [Adding devices](adding-devices.md) | Matter pairing codes, Wi-Fi, errors, the default fade |
| [Presets](presets.md) | Saving, applying and updating them |
| [Users](users.md) | Authorizing phones, admins, disabling and deleting |

**Reference**

| Page | What you'll find |
|---|---|
| [Algorithms](algorithms.md) | Server choice, races, switching, sliders, SSE parsing, colours |
| [Data model and API](data-model.md) | Endpoints used, models, tolerance to newer servers, what is stored on the phone |
| [Platforms](platforms.md) | Android and iOS permissions, backups, network rules |
| [Design](design.md) | Brand, icon, splash screen, app theme, texts |
| [Gotchas](gotchas.md) | Traps already met, and how the code avoids them |
| [Design decisions](decisions.md) | Choices made, reasons, alternatives rejected |
| [Glossary](glossary.md) | Project, Flutter and Matter terms |

**Working on it**

| Page | What you'll find |
|---|---|
| [Development](development.md) | Setup, code generation, conventions, tests |
| [Releasing](releasing.md) | CI, signed APKs, version numbers |
| [Troubleshooting](troubleshooting.md) | From what you see to what is wrong |

## At a glance

| | |
|---|---|
| Framework | Flutter 3.50.3 (pinned in `.fvmrc`), Dart ^3.14.3, Material 3 |
| Platforms | Android and iOS, portrait. Releases are built for Android only |
| State | `bloc` with `bloc_concurrency`; immutable states made with `freezed` |
| Navigation | `auto_route`; the root page is chosen from the session's state |
| Network | `dio` + `retrofit` for requests, a small parser of our own for server-sent events |
| Discovery | mDNS service `_ghiotta._tcp`, through `bonsoir` |
| Identity | One random UUID per server, kept in the Keystore or Keychain |
| Languages | English and Italian, through `slang` |
| App id | `best.prochetta.ghiotta` |

## Reading paths

- **New to the project**: [How it works](how-it-works.md) → [Architecture](architecture.md) →
  [Development](development.md)
- **The app doesn't connect**: [Troubleshooting](troubleshooting.md) → [Session](session.md) →
  [Server discovery](discovery.md)
- **Putting the server behind HTTPS**: [Tokens and security](tokens-and-security.md#moving-a-server-to-https) →
  [Gotchas](gotchas.md#https-and-certificates)
- **Changing something**: [Where to make a change](architecture.md#where-to-make-a-change) →
  [Development](development.md) → [Gotchas](gotchas.md)
- **Publishing a version**: [Releasing](releasing.md)

The server has [documentation of its own](https://github.com/proc-hetta/ghiotta-server/tree/master/docs), which is the
authority on the API and on Matter.
