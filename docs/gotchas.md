<img src="assets/logo.svg" align="right" width="72" alt="">

# Gotchas

[← Documentation](README.md)

Traps already met, or avoided on purpose. If a piece of code looks needlessly complicated, the reason is probably here.

- [Network and discovery](#network-and-discovery)
- [HTTPS and certificates](#https-and-certificates)
- [Session and tokens](#session-and-tokens)
- [Devices](#devices)
- [Flutter and BLoC](#flutter-and-bloc)
- [Platforms and tools](#platforms-and-tools)

## Network and discovery

| Gotcha | Consequence | How it's handled |
|---|---|---|
| **Android 17 blocks the local network silently.** | Timeouts and an empty discovery, with no error. | The permission is asked first; nothing starts without it. |
| **iOS doesn't tell whether the user refused.** | The search never ends. | After 10 s a hint with a button to the settings. |
| **Discovery started without access stays deaf** even once allowed. | The server is never found. | Discovery waits for the permission. |
| **A stopped discovery can't be restarted.** | An exception, or silence. | A new object each time. |
| **mDNS goodbyes can't be trusted**, in either direction. | A live server disappears, a dead one stays in Android's cache. | Disappearing is ignored; answering is what counts. |
| **IPv6 addresses may be link-local.** | They can't be reached without an interface. | IPv4 first. |
| **The same server is announced several times in a row.** | Repeated checks. | `distinct()` on the chosen server. |
| **A connection can die without closing**, e.g. when the Wi-Fi changes. | The list looks current and isn't. | 40 s of silence count as an interruption. |
| **`receiveTimeout` of a stream is per chunk**, not in total. | Convenient here, surprising elsewhere. | Used as silence detector; the check has a total `timeout` as well. |

**Known limits.** A server that this phone doesn't know may accept it at once, and is then the remembered one: see
[Threats and limits](tokens-and-security.md#threats-and-limits).

A remembered server that is switched off without a goodbye may stay in Android's mDNS cache. While it is
there it is still "the remembered one", and the app doesn't move to another.

## HTTPS and certificates

| Gotcha | Consequence | What to do |
|---|---|---|
| **A certificate is for a name.** Without `GHIOTTA_MDNS_HOST` the app uses the address. | The certificate doesn't match, or the pin holds an address that will change. | Always set the host together with `https`. |
| **Names in `.local` may not resolve through DNS.** They belong to mDNS, and phones treat them in different ways. | It works on one phone and not on the next. | Prefer an ordinary domain that resolves to the server's local address. Some routers block such answers ("DNS rebinding"): try it from a phone. |
| **Dart ignores the authorities installed on the phone.** | A certificate that the browser accepts is refused by the app. | The authority is in the app. |
| **Moving to HTTPS changes the token.** | Every phone shows the QR code again. | On purpose: see [Moving a server to HTTPS](tokens-and-security.md#moving-a-server-to-https). |
| **The pin has no way back.** | A server that returns to `http`, or changes name, is ignored in silence. | A new `GHIOTTA_SERVER_ID`, with the old address no longer answering, or clear the app's data. |
| **Traefik answers with its default certificate** when it has none for the name. | The app says it can't connect. | Check with `openssl s_client -connect host:443 -servername host`. |
| **A proxy may cut slow answers or gather streams.** | Adding a device fails after a minute; updates arrive in bursts. | Response timeout over 6 minutes; no compression on `text/event-stream`. |

## Session and tokens

| Gotcha | Consequence | How it's handled |
|---|---|---|
| **The check itself can get a 401.** | If that triggered a check, it would never stop. | `selfPath` is left out of `rejectionStream`. |
| **Restarting handlers isn't enough** when several events lead to the same request. | An old answer overwrites a new one. | [A counter](algorithms.md#the-last-one-wins). |
| **A 403 means two things.** For an admin, that they no longer are one; for the others, nothing new. | Useless checks. | Only an admin's 403 triggers one. |
| **Two loads at once could generate two tokens.** | The QR code shows one, requests carry the other. | Loads share one future. |
| **A failed read of the secure storage looks like an absent token.** | A new token, and the authorization lost. | A failure is an error, tried again at the next check. |
| **On Android the storage library deletes what it can't decrypt.** | The next read finds nothing: a new token, and the phone must be authorized again. | Accepted: that value could never be read again. See [Reading or generating it](tokens-and-security.md#reading-or-generating-it). |
| **An announcement proves nothing.** | Pinning its host would let anyone lock the server out. | The pin needs a server that accepts this phone over TLS. |
| **States and events are logged.** | Tokens and codes in the logs. | They are never in states; the events that carry them have no `toString`. |
| **`failed` during a session.** | Everything closes because the server restarted. | A session ends only when the server refuses. |

## Devices

| Gotcha | Consequence | How it's handled |
|---|---|---|
| **202 means accepted, not done.** | The state read right after is the old one. | The event stream tells when it changed. |
| **Some lamps misbehave when switched during a fade.** | They lose the brightness or ignore the command. | [One command at a time](algorithms.md#switching-a-device), after the fade. |
| **Lamps report levels while fading.** | The percentage dances. | Hidden while switching. |
| **Kelvin come back different.** Lamps count in mireds. | The slider would wait for a value that never comes. | A tolerance of 100 K. |
| **A blind reports where it is, not where it goes.** | The slider jumps back. | `target_position` first. |
| **White has no hue.** | The hue slider falls to red. | The last hue is remembered. |
| **An absent field isn't a null one.** | A thermometer without a reading becomes a generic sensor. | `DeviceState.has`. |
| **Removing a device removes its siblings.** | The whole power strip goes. | The confirmation names them. |
| **A 404 right after pairing.** The server may not list the device yet. | The fade isn't set. | 5 attempts, 500 ms apart. |
| **The timer of "Turn on for" isn't in the state.** | Other phones don't see it, and it is lost when the sheet closes. | Shown only by the sheet that started it. |

## Flutter and BLoC

| Gotcha | Consequence | How it's handled |
|---|---|---|
| **Equal states aren't emitted.** | The second identical error isn't shown. | Failures and outcomes have no equality. |
| **Handlers of different events run together**, even with `sequential()`. | Overlapping changes. | See [Architecture](architecture.md#how-blocs-are-written). |
| **Tabs are kept alive.** | Two floating buttons with the same hero tag fail when a page opens; the users list grows old. | `heroTag: null`; the list is loaded again when coming back. |
| **Dialogs open on the root navigator by default.** | They survive the end of the session. | `useRootNavigator: false`. |
| **A sheet covers the messages below it.** | An error nobody sees. | The sheet shows it. |
| **The bloc outlives the sheet.** | Reopening it would show the error of last time. | Sheets keep only what happened while open. |
| **`onShow` isn't called after `detached`.** | The app stays "hidden" while in front of the user. | `onResume` counts too. |
| **The camera reports the same code many times.** | Several submissions. | Codes count only in the scanning state; submissions are `droppable()`. |
| **QR codes in dark mode are light on dark.** | Many readers don't see them. | `tryInvert`. |

## Platforms and tools

| Gotcha | Consequence | How it's handled |
|---|---|---|
| **`allowBackup="false"` doesn't stop phone-to-phone transfers** since Android 12. | The token on two phones. | `data_extraction_rules.xml`. |
| **permission_handler says "denied"** for permissions older systems don't have. | The app would block on Android 16. | The SDK version is read first. |
| **The camera plugin asks for the microphone.** | A question that worries, with no reason. | Removed from the manifest. |
| **Android refuses an update signed with another key.** | It must be uninstalled, and the phone authorized again. | The release checks the signature; keep a copy of the key. |
| **Builds with `flutter run` use the debug key.** | The official APK can't replace them. | Uninstall first. |
| **The generated code isn't formatted like ours.** | CI would fail. | The format is checked before generating. |
| **Gradle may keep a deleted resource.** | An old drawable in the APK. | `flutter clean`. |
