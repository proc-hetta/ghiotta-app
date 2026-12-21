<img src="assets/logo.png" align="right" width="72" alt="">

# Data model and API

[← Documentation](README.md) · code: [lib/models](../lib/models), [lib/repos/api_client.dart](../lib/repos/api_client.dart)

The authority on the API is the
[server's reference](https://github.com/proc-hetta/ghiotta-server/blob/master/docs/features/http-api.md). This page says
what the app uses of it, and how.

## Endpoints used

All under `/api/v1`. 🛡️ marks those for admins.

| Request | Used for | Waits up to |
|---|---|---|
| `GET /authorized-devices/self` | the session's check | 10 s in total |
| `GET /devices/events` | the event stream | 40 s of silence |
| `POST /devices/{id}/actions` | every control | 30 s |
| `PUT /devices/{id}/name` 🛡️ | renaming | 30 s |
| `POST /presets/{id}/apply` | applying | 2 min |
| `POST /presets`, `PATCH`, `DELETE /presets/{id}` 🛡️ | managing presets | 30 s |
| `POST /matter/commission` 🛡️ | adding a device | 7 min |
| `DELETE /matter/nodes/{id}` 🛡️ | removing a device | 30 s |
| `GET`, `POST /authorized-devices`, `PATCH`, `DELETE /authorized-devices/{id}` 🛡️ | managing users | 30 s |

Connecting may take 10 s in every case. 30 s is longer than the server waits for a device, so the app hears the server's
own error rather than giving up first.

`ApiClient` also describes the plain `GET` routes for devices and presets, and `GET /matter/status`. No page calls them,
since the event stream carries the same data.

## Main types

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
classDiagram
    class DeviceFeed {
        devices: List~DeviceState~?
        presets: List~Preset~?
        isMatterConnected: bool
        isInterrupted: bool
    }
    class DeviceState {
        id: DeviceId
        name: String?
        kind: DeviceKind
        subtype: DeviceSubtype?
        online: bool
        actions: List~ActionKind~
        on, brightness, color…
        has(key) bool
    }
    class DeviceId {
        nodeId: int
        endpointId: int
    }
    class Preset {
        id: int
        name: String
    }
    class PresetEntry {
        id: DeviceId
        state: PresetState
    }
    class AuthorizedDevice {
        id: int
        name: String
        admin: bool
        enabled: bool
    }
    DeviceFeed o-- DeviceState
    DeviceFeed o-- Preset
    DeviceState --> DeviceId
    Preset *-- PresetEntry
    PresetEntry --> DeviceId
```

`AuthorizedDevice` stands alone: users don't come with the feed. The API never returns tokens.

Everything is immutable and compared by value, thanks to `freezed`. JSON keys are in snake case, set once for all in
[build.yaml](../build.yaml).

## Absent is not null

For a device's state there is a difference between "doesn't have it" and "doesn't know it":

| JSON | Meaning | The app |
|---|---|---|
| no `battery` key | the device has no battery | shows nothing |
| `"battery": null` | it has one, whose level isn't known now | shows nothing for a battery, "No reading" for a sensor |
| `"battery": 80` | known | shows it |

Dart sees `null` in the first two. `DeviceState.has('battery')` tells them apart, thanks to `fields`, the set of keys
that the server sent. It is how a thermometer without a reading remains a thermometer.

## Tolerance to newer servers

The server may be updated before the phones. What it adds must not break them:

| The server adds | The app |
|---|---|
| a field | ignores it |
| a value to an enum | `unknown` for kinds and error kinds, `null` for the others |
| a value to a list, such as a new action | leaves it out of the list |
| an event, or a colour mode | the `unknown` variant, which does nothing |

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
flowchart LR
    s["Newer server:<br/>kind: vacuum,<br/>actions: on, off, dock"] --> p["Parsing"]
    p --> d["kind: unknown<br/>actions: on, off"]
    d --> u["'Device', with a switch<br/>that works"]
```

To support something new: add the value to its enum, or the variant to its union, generate the code, then give it an
icon, a name in both languages and a control.

## Stored on the phone

The app keeps very little: which server to use, where it may be trusted, and the tokens. Devices, presets and users are
never written. Two classes read and write everything: [`ServerStore`](../lib/repos/server_store.dart) and
[`TokenStore`](../lib/repos/token_store.dart).

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
flowchart LR
    ss["ServerStore"]
    ts["TokenStore"]
    subgraph prefs["Preferences, in the clear"]
        srv["servers<br/><i>one JSON: the remembered server,<br/>and the host of each HTTPS one</i>"]
    end
    subgraph sec["Secure storage, encrypted"]
        t1["token_&lt;server id&gt;<br/><i>one per HTTP server</i>"]
        t2["token_&lt;server id&gt;_&lt;host&gt;<br/><i>one per HTTPS server and host</i>"]
    end
    ss --> srv
    ts --> t1 & t2
```

### Preferences

`SharedPreferencesWithCache`: loaded in memory once, before the first page, and read from there. There is a single key,
`servers`, whose value is a string with this JSON:

```json
{
  "remembered": {
    "id": "8134f6d9-7d21-4ba0-87ca-1bfabbc6bd15",
    "url": "https://home.example"
  },
  "secureHosts": {
    "8134f6d9-7d21-4ba0-87ca-1bfabbc6bd15": "home.example"
  }
}
```

| Field | Value |
|---|---|
| `remembered` | the last server that accepted this phone |
| `remembered.id` | its id, as announced |
| `remembered.url` | its last working address: scheme, host, and port if not the usual one. No path |
| `secureHosts` | for each server that accepted this phone **over HTTPS**, by id, the only host at which it is trusted. Name only: no scheme, no port |

The example is a phone that uses its server at home over HTTPS. If it now connected to a test server over HTTP,
`remembered` would change and `secureHosts` would not: HTTP has no pin, and the one of the home must outlive the visit.

| What is found at startup | Effect |
|---|---|
| a valid `remembered` | connects there at once |
| no `remembered`, or one without id, address or host | no server: waits for discovery |
| no entry in `secureHosts` for a server | trusted wherever it is announced |
| nothing, or something that isn't JSON | like a new installation, except for the tokens: discovery finds the server, the same token is used, and the JSON is written again. The pins are lost until then |

- `ServerStore.remember` writes at the end of a successful check, and only if something changed. A server that refuses
  the phone is never remembered.
- Everything is written together, so the address and the pin can't disagree. If writing fails, the next check tries
  again.
- **No host is ever deleted.** To remove a pin, clear the app's data.
- There is no version number: a change of format must cope with old values. Reading ignores what it doesn't recognize.

### Secure storage

| Key | Value | Example of key |
|---|---|---|
| `token_<server id>` | the token for a server reached over HTTP, a UUID v4 | `token_8134f6d9-7d21-4ba0-87ca-1bfabbc6bd15` |
| `token_<server id>_<host>` | the token for a server reached over HTTPS at that host | `token_8134f6d9-7d21-4ba0-87ca-1bfabbc6bd15_home.example` |

When each is chosen, created and replaced is in
[Tokens and security](tokens-and-security.md#which-token-goes-where).

### Why two storages

The two kinds of data need opposite things:

| | Tokens | Server and pins |
|---|---|---|
| Secret? | yes: whoever has one can act as this phone | no: every announcement contains them |
| Needed when? | before the first request, which can wait | at once, to decide the first page |
| If they can't be read? | an error, tried again | as if there were none |
| After uninstalling on iOS | useful: no need to authorize again | harmful: a wrong pin would survive the reinstallation meant to remove it |

- **Only preferences** would leave the tokens unencrypted among the app's files.
- **Only secure storage** would work, with drawbacks: each read is asynchronous, slower and may fail, so the app would
  need a waiting state before it even knew where to connect. And on iOS the Keychain survives uninstalling.

### Why separate keys for tokens, and one JSON for the rest

As a rule: **what must be true together goes in one JSON; what lives by itself gets its own key.**

| | One key each | One JSON |
|---|---|---|
| Adding or changing a value | touches nothing else | reads and rewrites everything: two at once can lose one |
| A value that can't be read | only that one is lost | all are |
| Values that depend on each other | may be half written | change together |
| Structure | hidden in the names of the keys | visible |

**Tokens are independent**, so they have a key each. Loading one never rewrites another. It matters most on Android,
where the library [deletes what it can't decrypt](tokens-and-security.md#reading-or-generating-it): with a single JSON,
one damaged value would cost the authorization on every server.

**The server's id, address and pin belong together**, so they share a JSON. An address without its id means nothing, and
a new address without its pin would leave the server unprotected. Rewriting it all is no problem: it is small, and only
the session writes it, one check at a time.

### Where they really are

| | Android | iOS |
|---|---|---|
| Preferences | Jetpack DataStore `FlutterSharedPreferences`, not the XML file of that name | `NSUserDefaults` of the app |
| Secure storage | `FlutterSecureStorage` preferences, encrypted with AES-GCM; its key is protected by the Keystore | Keychain, `first_unlock_this_device` |
| Kept when uninstalling | nothing | the Keychain only |
| Backups and new phones | excluded | tokens excluded |

Only in memory, and gone when the app closes: the token in use and the tokens already read.

## Checks before sending

They mirror the server's, to disable a button rather than show an error. The server has the last word.

| Value | Rule |
|---|---|
| user's name | 5–30 characters |
| device's name | 1–64 |
| device's name while adding | 1–60 |
| preset's name | 1–64, and at least one device |
| Wi-Fi network | 1–32 |
| token | a UUID |
| Matter code | [see Adding devices](adding-devices.md#the-code) |

## Errors

The server describes errors with `application/problem+json`. The app decides by **status** and shows its own texts:
the server's are in English and meant for developers.
