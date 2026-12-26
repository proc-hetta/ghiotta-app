<img src="assets/logo.svg" align="right" width="72" alt="">

# Tokens and security

[← Documentation](README.md) · code: [token_store.dart](../lib/repos/token_store.dart), [server_store.dart](../lib/repos/server_store.dart),
[api.dart](../lib/repos/api.dart), [main.dart](../lib/main.dart) · tests: [test/repos](../test/repos)

A phone is identified by a **token**: a random UUID (version 4) sent as `Authorization: Bearer …`. There are no user
names, no passwords and no login request. The token isn't issued by the server: **the phone invents it, and an admin makes
the server accept it**. Nothing expires: it is valid until an admin disables or deletes the phone.

| Question | Answer |
|---|---|
| Who creates it? | the phone, the first time it needs one for a server |
| How many are there? | one per server, and per host over HTTPS |
| Where is it on the phone? | in the secure storage, and in memory while that server is in use |
| Where is it on the server? | only its SHA-256, beside the phone's name, `admin` and `enabled` |
| How does the server learn it? | an admin's phone reads it from the QR code and registers it |
| What does it say about rights? | nothing: the server looks them up at each request |
| When is it replaced? | when it can't be read any more; never because it was refused |

- [From the server to the token](#from-the-server-to-the-token)
- [Which token goes where](#which-token-goes-where)
- [Reading or generating it](#reading-or-generating-it)
- [Sending it](#sending-it)
- [What the server's answer means](#what-the-servers-answer-means)
- [The life of a token](#the-life-of-a-token)
- [What happens to the token when…](#what-happens-to-the-token-when)

## From the server to the token

Three classes share the work:

| Class | Knows |
|---|---|
| `ServerStore` | which server to use at the next start, and where each may be trusted |
| `TokenStore` | the token of each server: it reads or generates them |
| `ApiRepo` | the server in use and *its* token, in memory; it adds the token to the requests |

The server comes first, always, because the token depends on it.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
sequenceDiagram
    autonumber
    participant B as SessionBloc
    participant A as ApiRepo
    participant K as TokenStore
    participant S as Server
    participant M as ServerStore
    B->>A: setServer(id, url)
    A->>A: other token key? forget the token in memory
    B->>A: loadAuthToken()
    A->>K: load(server)
    K->>K: read "token_…" from the secure storage
    opt nothing there, or not a UUID
        K->>K: generate a UUID v4 and write it
    end
    K-->>A: token
    B->>A: getSelfAuthorizedDevice()
    A->>S: GET /authorized-devices/self, Bearer token
    alt registered and enabled
        S-->>B: 200: name, admin, enabled
        B->>M: remember(server)
    else unknown or disabled
        S-->>B: 401
        B->>B: unauthorized: show the token as a QR code
    end
```

Every [check of the session](session.md#the-check) goes through these steps, from the third on. After the first time `loadAuthToken` finds
the answer in memory, so it costs nothing.

At startup `ApiRepo` is created with the server that `ServerStore` found in the
[preferences](data-model.md#preferences), so the first step is already taken. Between `setServer` and the end of `loadAuthToken`, `authToken` is `null` and
requests leave without a token: only the session makes requests then, and it waits.

## Which token goes where

Each server has a token of its own. The name under which it is stored, given by `TokenStore.keyOf`, depends on how the
server is reached:

| Server reached with | Stored as | So the token belongs to |
|---|---|---|
| `http` | `token_<server id>` | whoever announces that id |
| `https` | `token_<server id>_<host>` | that id **at that host**, which the certificate proves |

For the server with id `8134f6d9-…`:

| Reached at | Key | Token |
|---|---|---|
| `http://192.168.1.10:8000` | `token_8134f6d9-…` | A |
| `http://192.168.1.77:8000`, after its address changed | `token_8134f6d9-…` | A: same key |
| `https://home.example` | `token_8134f6d9-…_home.example` | B: a new one |
| `https://home.example:8443` | `token_8134f6d9-…_home.example` | B: the port doesn't count |
| `https://evil.example`, pretending to be it | `token_8134f6d9-…_evil.example` | C: worth nothing at home |

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
flowchart TD
    srv(["setServer(id, url)"]) --> sch{"https?"}
    sch -->|no| k1["key = token_id"]
    sch -->|yes| k2["key = token_id_host"]
    k1 & k2 --> same{"Same key as<br/>the current server?"}
    same -->|yes| keep["Keep the token in memory<br/>(only the address changed)"]
    same -->|no| clear["Forget it"]
    clear --> load["loadAuthToken:<br/>read the other one, or generate it"]
```

**Why not one token per phone?** The first server met, a neighbour's or a malicious one, would receive the token that
opens the real home. With one per server, it learns a token that is worth nothing elsewhere.

**Why does HTTPS have another one?** The `http` one travelled in the clear, and anybody may have read it. It must not be
the key to a server that is now protected.

## Reading or generating it

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
flowchart TD
    a(["loadAuthToken"]) --> f{"A read of this key<br/>already started?"}
    f -->|yes| w["Wait for the same one"]
    f -->|no| r["Read the secure storage"]
    r -->|error| e["Forget the attempt, report it:<br/>the next check tries again"]
    r --> u{"A UUID?"}
    u -->|yes| t["Use it"]
    u -->|"no, or nothing"| g["Generate, write, use it"]
    w & t & g --> c{"Still the same<br/>server?"}
    c -->|yes| set["It becomes authToken"]
    c -->|no| drop(["Dropped: that server<br/>is no longer in use"])
```

- **One read per key.** Two loads at the same time share one future. Otherwise each could generate a token: the QR code
  would show one, and the requests carry the other.
- **Written before being used.** A token shown to an admin is already stored, so closing the app can't lose it.
- **The server may change while reading.** The result only counts if its key is still that of the server in use.
- **A read that fails isn't an absent token.** It is an error, shown as a failed connection and tried again after 5
  seconds. Generating a new token there would cost the authorization for a temporary problem.

**On Android there is an exception**, which comes from the storage library: a value that *can't be decrypted* is deleted
by the library itself (`resetOnError`, on by default), which then answers that there is nothing. The app generates a new
token, and the phone must be authorized again. The alternative would be an app that fails forever, since a value whose
key is gone will never be readable. The old entry stays among the users: an admin should delete it.

## Sending it

An interceptor adds the header, so no page or bloc ever handles it.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
flowchart LR
    q(["Request"]) --> h{"Token loaded?"}
    h -->|no| n["Sent without it"]
    h -->|yes| m{"Same scheme, host and port<br/>as the current server?"}
    m -->|no| n
    m -->|yes| y["Authorization: Bearer token"]
```

- The event stream goes through the same interceptor.
- Redirects are not followed: the API has none, and one could only lead the token elsewhere.
- Besides the interceptor, only the QR code page reads `authToken`.

## What the server's answer means

The server hashes the token, looks for the hash, and checks `enabled` and, on admin routes, `admin`.

| Answer | To the session's check | To any other request |
|---|---|---|
| 2xx | accepted; the body tells name and role | |
| 401 | unknown or disabled: QR code | starts a check |
| 403 | treated like a 401 | starts a check, if this phone thinks it is an admin |
| `enabled: false` in a 200 | treated like a 401 | |
| no answer, 5xx | nothing is known: retry, and a session in progress goes on | the page shows the error |

Other requests never decide by themselves. They reach the session through `ApiRepo.rejectionStream`, and the check has
the last word: see [Session](session.md#what-starts-a-check).

**A refusal never replaces the token.** A new one would be refused just the same until an admin acts, and the admin might
only have to enable the old one again.

## The life of a token

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
stateDiagram-v2
    [*] --> Generated: first contact with a server
    Generated --> Accepted: an admin registers it
    Accepted --> Disabled: an admin disables it
    Disabled --> Accepted: enabled again
    Accepted --> Unknown: an admin deletes it
    Disabled --> Unknown: an admin deletes it
    Unknown --> Accepted: registered again
```

*Generated*, *Disabled* and *Unknown* look the same from the phone: a 401, and the QR code on screen. All three end by
themselves within 5 seconds of the admin's action, since the check is repeated.

## What happens to the token when…

| Event | Token | Authorize again? |
|---|---|---|
| the app is closed, updated, or the phone restarted | the same | no |
| the server restarts, or changes address over `http` | the same | no |
| the server changes port over `https` | the same | no |
| the phone is disabled, then enabled | the same | no |
| the phone is deleted from the users | the same | yes, with the same QR code |
| the server moves to `https` | a new one | yes, see [below](#moving-a-server-to-https) |
| the server changes its `https` name, with the same id | the same, but the server is **ignored** at the new name | not enough: it needs a new id too |
| the server gets a new `GHIOTTA_SERVER_ID`, at the same address | the same: the phone goes on using the old id | no, unless the database is new |
| the server gets a new `GHIOTTA_SERVER_ID`, and the old address no longer answers | a new one | yes |
| the server's database is recreated with the same id | the same | yes: the server has forgotten it |
| the phone visits another server and comes back | the one it had for each | no |
| the app's data are cleared, or it is uninstalled on Android | a new one | yes |
| the app is uninstalled and installed again on iOS | the same: the Keychain keeps it | no |
| the user moves to a new phone | a new one: tokens aren't copied | yes |

Tokens of servers no longer used are never deleted. They are worth nothing without that server.

## Pinning the HTTPS host

mDNS has no authentication: anybody on the network can announce any `id`. The ids aren't secret either, since they are
in every announcement. Two measures keep a token away from an impostor.

**The host is part of the key.** An impostor announcing the right id at another HTTPS host gets a different, worthless
token.

**A server that proved its host is only trusted there.** Otherwise the impostor could announce the right id over plain
`http`. `isTrusted` rejects it:

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
flowchart TD
    a(["Announced: id, url"]) --> p{"A secure host is<br/>known for this id?"}
    p -->|no| ok["Trusted"]
    p -->|yes| s{"https, and the<br/>same host?"}
    s -->|yes| ok
    s -->|no| no["Ignored"]
```

The host is pinned when the server **accepts** this phone over HTTPS, in the preferences, under `secureHosts`. An
announcement alone never pins anything. If it did, one false announcement would lock the real server out. The port isn't
pinned, because the certificate doesn't cover it.

**Until then there is no pin**, not even if the server has already answered with a 401. While a new phone shows its QR
code, an impostor could announce the same id over plain `http`: the phone would switch to it and show the QR code of
*another* token, which the admin would register at the real server and the impostor would know. Remembering the host from
the first answer would narrow this window without closing it, since the impostor could just as well announce itself first.
It isn't worth a second kind of pin. Authorize phones when you trust who is on the network.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
sequenceDiagram
    autonumber
    participant P as Phone
    participant H as Home: id X, https://home.example
    participant E as Impostor
    P->>H: check, over a verified connection
    H-->>P: 200
    P->>P: pin X to home.example
    E-->>P: mDNS: I am X, at http://10.0.0.66
    P->>P: X must be https at home.example: ignored
    E-->>P: mDNS: I am X, at https://evil.example
    P->>P: ignored
    E-->>P: mDNS: I am X, at https://home.example, my address
    P->>E: TLS handshake
    E--xP: no valid certificate for home.example
```

## The certificate authority

At home Traefik gets its certificates from a private authority, which phones don't know. The app carries its public
certificate and trusts it **in addition to** the public ones.

| | |
|---|---|
| File | [assets/ca/prochetta_root_ca.pem](../assets/ca/prochetta_root_ca.pem), certificate only |
| Subject | `O=Prochetta CA, CN=Prochetta CA Root CA` |
| Key | EC P-256; may sign one level of intermediate authorities |
| Valid | 24 August 2026 – 21 August 2036 |
| SHA-256 | `91:C3:6F:4A:F2:55:AE:75:1C:0E:B1:BE:CC:0F:C4:E1:4C:6B:8F:49:D7:F0:B8:B3:1C:7F:46:96:7F:67:49:3D` |

Compare it with the one on the authority's own machine before relying on it:

```sh
openssl x509 -in assets/ca/prochetta_root_ca.pem -noout -subject -dates -fingerprint -sha256
```

- It is added to `SecurityContext.defaultContext` before the first request. Dart has its own TLS stack: it ignores
  authorities installed by the user, and Android's network security configuration.
- Trust is limited to this app. Nothing is installed on the phone.
- The authority has no name constraints. Whoever holds its key could issue a certificate that the app accepts for *any*
  host, so the key deserves the same care as the home itself.
- **To replace it** before it expires: add the new certificate beside the old one, load both, release, and change the
  server's certificate only when the phones are updated.

## Moving a server to HTTPS

1. Get a certificate for a name that the phones can resolve, from the authority above or a public one.
2. Have Traefik route `/api` to the server. Its response timeout must be longer than 6 minutes, which
   [adding a device](adding-devices.md) can take, and compression must leave `text/event-stream` alone.
3. On the server set `GHIOTTA_MDNS_SCHEME=https`, `GHIOTTA_MDNS_PORT=443` and `GHIOTTA_MDNS_HOST` to that name.
4. Make sure the plain port can't be reached from the network any more.
5. **Authorize every phone again, starting with an admin.** Their HTTPS token is a new one, on purpose: the old one
   travelled unencrypted. Before switching, plan how the first admin gets in, as with a new server.

There is no automatic way back. A phone that pinned the host ignores the same id over `http` or at another name. If the
name must change, give the server a new `GHIOTTA_SERVER_ID` and stop answering at the old name, or clear the app's data
on each phone; both mean authorizing the phones again.

## What the phone stores

Tokens go in the secure storage; the address of the server and the pin in the preferences, since they aren't secret.
Every key, with its format, an example and [the reasons](data-model.md#why-two-storages), is in
[Data model](data-model.md#stored-on-the-phone). Nothing goes into backups or to a new phone: see
[Platforms](platforms.md#backups).

## Threats and limits

| Threat | Over `http` | Over `https` |
|---|---|---|
| Someone listening on the network reads the token | **possible** | prevented by encryption |
| A false server with *another* id | gets a token of its own, useless elsewhere. It may accept the phone and show a false home: see below | same |
| A false server with *the same* id | **gets the token** | prevented by certificate and pin, after the first contact |
| A false server at the very first contact | possible | possible: [there is no pin yet](#pinning-the-https-host). The token it gets opens nothing until an admin registers it |
| A stolen, unlocked phone | an admin disables it from the Users tab | same |
| A QR code photographed while shown | whoever has it can act as that phone once authorized | same |
| Tokens in logs | header hidden, bodies not logged, no logs in releases | same |

**A false server that accepts everyone.** It is tried only when the phone has no server, or when its own doesn't answer.
If it then accepts the phone, it becomes the remembered one, and is preferred from then on. It learns nothing about the
real home, but anything typed there, such as a Wi-Fi password, goes to it. The way out is to clear the app's data, or to
make the false server unreachable. HTTPS doesn't prevent this: the id is new, so there is no pin to break.

Plain `http` is meant for a home network whose members are trusted, and for development. Everything else needs `https`.
