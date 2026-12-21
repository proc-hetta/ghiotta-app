<img src="assets/logo.png" align="right" width="72" alt="">

# Users

[← Documentation](README.md) · code: [lib/pages/dashboard/authorized_devices.dart](../lib/pages/dashboard/authorized_devices.dart),
[lib/blocs/authorized_devices.dart](../lib/blocs/authorized_devices.dart),
[lib/blocs/add_authorized_device.dart](../lib/blocs/add_authorized_device.dart)

A user is a phone, a tablet or a wall panel: whatever holds a token. The code and the API call them *authorized
devices*; the tab says Users so as not to confuse them with lamps. Only admins see it.

## Authorizing a phone

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
sequenceDiagram
    autonumber
    participant N as New phone
    participant A as Admin's phone
    participant S as Server
    N->>N: shows its token as a QR code
    A->>N: scans it
    A->>A: is it a UUID?
    A->>S: POST /authorized-devices {name, admin, token}
    S-->>A: 201, or 409 if name or token are taken
    N->>S: check, every 5 s
    S-->>N: 200
    N->>N: dashboard
```

The new phone needs no confirmation: its next check finds out. The token can't be typed or pasted, which leaves no reason
to send it through a chat.

The scanner also reads inverted codes, light on dark, because the QR code follows the theme of the phone that shows it.

## Rights

| | Disabled | User | Admin |
|---|:-:|:-:|:-:|
| Switch and adjust devices, apply presets | – | ✓ | ✓ |
| Add, rename, remove devices | – | – | ✓ |
| Create, change, delete presets | – | – | ✓ |
| Manage users | – | – | ✓ |

**Disabling** keeps the name and the token: enabling again is enough to come back. **Deleting** forgets both: the phone
must be authorized again, with the same QR code. Both take effect at the next request, and end the event stream.

## Acting on oneself

An admin may demote, disable or delete their own phone, after a warning that only another admin can undo it. The server
refuses (422) when no enabled admin would be left, and the app explains why.

## Keeping the list current

The event stream doesn't cover users, so the list is loaded when the tab is opened, when coming back to it, after
closing the page that adds one, after each change, and when pulled down.

Loads and changes can overlap. Changes run one at a time and each is followed by a load; a counter makes sure that a load
started *before* a change can't bring the old list back. See [Algorithms](algorithms.md#the-last-one-wins).

The list is ordered by id, because the server's order isn't stable. Names have 5 to 30 characters.

## Noticing one's own changes

| Change made by another admin | Noticed |
|---|---|
| this phone was disabled or deleted | within seconds if the dashboard is open: the stream ends, and its reconnection 5 s later is refused; otherwise at the next request |
| it is no longer an admin | at the first admin request (403), or within 30 seconds |
| it became an admin, or was renamed | within 30 seconds, or when the app is shown again |
