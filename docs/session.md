<img src="assets/logo.svg" align="right" width="72" alt="">

# Session

[← Documentation](README.md) · code: [lib/blocs/session.dart](../lib/blocs/session.dart) · tests:
[test/blocs/session_test.dart](../test/blocs/session_test.dart)

`SessionBloc` answers one question: *which server are we talking to, and does it accept us?* Everything else follows
from its state, starting with [the page shown](navigation.md#the-root-follows-the-session).

## States

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
stateDiagram-v2
    [*] --> searching: no server remembered
    [*] --> connecting: one is remembered
    searching --> connecting: server found
    connecting --> authenticated: accepted
    connecting --> unauthorized: refused
    connecting --> failed: no answer
    unauthorized --> authenticated: accepted
    authenticated --> unauthorized: refused
    failed --> authenticated: accepted
    failed --> unauthorized: refused
    unauthorized --> failed: no answer
```

| State | Carries | Meaning |
|---|---|---|
| `searching` | | no server known yet |
| `networkDenied` | | the local network can't be used |
| `connecting` | server | first answer awaited |
| `unauthorized` | server | it answered, but doesn't accept the token |
| `authenticated` | server, this device | accepted; the device tells the name and whether it is an admin |
| `failed` | server, error | it didn't answer, or not as expected |

None carries the token, because states are logged. The QR page reads it from `ApiRepo`.

*Accepted* is a 200 for an enabled device; *refused* is a 401, a 403 or a disabled device; *no answer* is everything else.
Two moves are left out of the diagram, because they start from any state:

- to `connecting`, when discovery brings a new address or a better server;
- to `networkDenied`, when the access to the network is refused. Once granted, the session goes on to `connecting`, or to
  `searching` without a server.

## The check

A check is one request, `GET /authorized-devices/self`, limited to 10 seconds in total. It costs the server a lookup,
and its answer is everything the session needs.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
flowchart TD
    begin(["Check"]) --> vis{"App visible?"}
    vis -->|no| nothing(["Nothing: it starts again when shown"])
    vis -->|yes| acc{"Local network?"}
    acc -->|"not answered yet"| wait(["Wait for the user"])
    acc -->|no| den["networkDenied"]
    acc -->|yes| srv{"A server?"}
    srv -->|no| sea["searching"]
    srv -->|yes| new{"Same server<br/>as in the state?"}
    new -->|no| con["connecting"] --> ask
    new -->|"yes: keep the state"| ask["Ask the server"]
    ask --> last{"Still the<br/>latest check?"}
    last -->|no| drop(["Drop the result"])
    last -->|yes| fail{"No answer, during<br/>a session?"}
    fail -->|yes| keep["Keep the session"]
    fail -->|no| emit["Emit the result"]
    keep & emit --> timer["Next check:<br/>30 s if authenticated, else 5 s"]
```

Three details make it quiet:

- **No flicker.** Checking the same server again keeps the current state until there is an answer.
- **A session survives an unreachable server.** Pages already say when the connection is lost. Closing everything
  because the router restarted would lose what the user was typing. A session ends only when the server *says* no.
- **Only the last check counts.** Checks can start for several reasons at once: see
  [Algorithms](algorithms.md#the-last-one-wins).

## What starts a check

| Trigger | Event | Notes |
|---|---|---|
| the app starts | `checkRequested` | from the constructor |
| timer: 5 s, or 30 s in a session | `checkRequested` | the next one is set when a check ends, so they never pile up |
| a request got 401 | `checkRequested` | only during a session |
| a request got 403 | `checkRequested` | only if this phone believes it is an admin |
| discovery found a server | `serverFound` | only a new address, a better server, or any after a failure |
| the permission changed | `networkAccessChanged` | |
| the app is shown | `appShown` | hiding it stops the timer and drops the check in progress |

**Why 30 seconds.** The server doesn't push changes about users. Asking again is how the app learns that it became an
admin; losing the role is often noticed sooner, through a 403.

**Why the check itself is excluded.** Requests refused with 401 or 403 reach the session through
`ApiRepo.rejectionStream`. The check's own refusals are left out: they would start another check, endlessly.

## Which server

Usually there is one. With several, for example a test server beside the real one,
[`chooseServer`](../lib/blocs/choose_server.dart) decides:

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
flowchart TD
    ann(["Servers announced"]) --> trust["Leave out those not trusted<br/>(HTTPS pin)"]
    trust --> rem{"The remembered one<br/>is there?"}
    rem -->|yes| userem["Use it"]
    rem -->|no| free{"No server yet, or the<br/>current one failed?"}
    free -->|yes| oth{"Another one?"}
    oth -->|yes| useoth["Use the next one"]
    oth -->|no| cur
    free -->|no| cur["Keep the current one,<br/>at its announced address"]
```

- The **remembered** server is the last that accepted this phone. It always wins, **even when it doesn't answer**: as long
  as it is announced, no other is tried.
- A server that works is never left for an unknown one.
- After a failure, if the remembered one isn't announced, the next check goes to the server announced after the
  current one, starting over at the end of the list: each has its turn, until one answers.
- Servers are told apart by id. A new id announced at the *same* address isn't noticed while that address answers: the
  session goes on under the old id.
- Untrusted servers are those that [break their HTTPS pin](tokens-and-security.md#pinning-the-https-host).

A server is remembered only once it accepted this phone, so passing by a friend's house doesn't replace the one at home.

## Timings

| Constant | Value | Why |
|---|---|---|
| `retryDelay` | 5 s | someone is looking at a QR code or a spinner |
| `refreshDelay` | 30 s | nobody is waiting |
| `checkTimeout` | 10 s | a server that accepts the connection and never answers must not stop the retries |
