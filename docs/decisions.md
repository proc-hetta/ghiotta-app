<img src="assets/logo.png" align="right" width="72" alt="">

# Design decisions

[← Documentation](README.md)

## Connecting

| Decision | Why | Rejected |
|---|---|---|
| **Find the server by itself**, no field for an address | nobody at home knows it, and it changes | typing it: also a way to be led to a false server |
| **Connect to the remembered server before discovery** | the dashboard opens at once | waiting for mDNS, which takes seconds and sometimes fails |
| **The phone invents the token** and shows it | nothing secret travels to a phone not yet authorized; no password to choose | a code issued by the server, which would need an open endpoint |
| **Tokens only by QR code** | whoever authorizes is standing next to the phone | pasting it: tokens would end up in chats |
| **One token per server** | a server learns nothing useful about another | one per phone |
| **HTTPS token tied to the host** | the certificate proves the host, not the id | tied to the id alone, which anyone can announce |
| **Pin the host, not the certificate** | certificates are renewed often | pinning the certificate: every renewal would lock phones out |
| **Pin only once accepted** | one kind of pin, easy to reason about | pinning at the first answer too: it narrows [a small window](tokens-and-security.md#pinning-the-https-host) without closing it |
| **The authority inside the app** | Dart ignores the ones on the phone, and installing one there would affect every app | accepting any certificate, which would make TLS pointless |
| **The scheme comes from the announcement** | development and home use the same app | https only: no use before the proxy is ready |

## Session

| Decision | Why | Rejected |
|---|---|---|
| **One bloc for the whole session** | the page depends on network, server and rights together | a bloc for discovery beside it: two half-states to keep in agreement |
| **Ask again every 30 s** | the server doesn't tell about users | a new kind of event: worth it only if 30 s became too long |
| **401 and 403 start a check** instead of ending the session | the check is the only judge, so there is one path | acting on the status: a single odd 403 would close everything |
| **An unreachable server doesn't end a session** | a restart, or a moment without Wi-Fi, is an ordinary event | going back to the search page |

## Data

| Decision | Why | Rejected |
|---|---|---|
| **One stream for devices and presets** | always current, even for changes made elsewhere | polling: slower, and more traffic |
| **Commands don't edit the lists** | the server's report is the truth | editing locally and correcting later |
| **Except for switches and sliders** | waiting would feel broken | showing only reported states |
| **Controls follow `actions`** | new lamps work without an update | tables by kind or model |
| **Nothing stored but tokens and the server** | an old state is worse than none | a cache of the devices |
| **Two storages**: tokens encrypted, the rest in the preferences | [they need opposite things](data-model.md#why-two-storages) | one: either tokens in the clear, or an app that must wait before knowing where to connect |
| **A key per token, one JSON for the server** | [independent things apart, dependent ones together](data-model.md#why-separate-keys-for-tokens-and-one-json-for-the-rest) | the same shape for both |
| **An own parser for server-sent events** | forty lines, with the shared `dio` and its token | another library with another HTTP client |

## App

| Decision | Why | Rejected |
|---|---|---|
| **Generated code isn't in Git** | no conflicts, no stale files | committing it: faster to start, but it drifts |
| **No logs in releases** | they tell what happens at home, and nobody reads them | a log page |
| **APK from GitHub** | a few phones, all known | a store: review, accounts and policies for one household |
| **No iOS releases** | every way to install outside the store needs constant care | sideloading, tried and dropped |
| **Disable and delete are separate** | a lost phone may be found again | only deleting |
