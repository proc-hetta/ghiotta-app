<img src="assets/logo.png" align="right" width="72" alt="">

# Adding devices

[← Documentation](README.md) · code: [lib/pages/add_smart_device.dart](../lib/pages/add_smart_device.dart),
[lib/blocs/add_smart_device.dart](../lib/blocs/add_smart_device.dart)

Admins add a Matter device from its pairing code. The phone only reads the code: **the server does the commissioning**,
so the device must be within reach of the server, not of the phone.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
stateDiagram-v2
    [*] --> scanning
    scanning --> editing: code scanned,<br/>or to be typed
    editing --> scanning: scan again
    editing --> saving: Add
    saving --> editing: error
    saving --> added: 201
    added --> [*]: page closed
```

A QR code that isn't a Matter one leaves the page scanning, with a message. In the code `saving` is `editing` with `isSaving: true`.

## The code

`isValidMatterCode` accepts what the server accepts:

| Form | Example of its shape |
|---|---|
| QR code | `MT:` followed by letters, digits, `-` and `.` |
| manual code | 11 digits, or 21 for products that need vendor and product |
| setup PIN | 8 digits |

Spaces and dashes in numbers are ignored, since boxes print them in groups. The check only spares a pointless request:
whether the code is right is for the server and the device to say.

A code is a secret, as it lets anyone take the device. It stays in a private field of the bloc, never in the state, and
the events that carry it are logged without their content.

## Wi-Fi

The switch "It's a new Wi-Fi device" asks for the network and its password, for devices that have never been online and
receive them over Bluetooth from the server. The server keeps them, so they are needed once. They aren't needed for
Thread or Ethernet devices, nor for those already on the network.

## Waiting

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
sequenceDiagram
    autonumber
    participant P as Phone
    participant S as Server
    participant D as Device
    P->>S: POST /matter/commission (waits up to 7 min)
    S->>D: looks for it, up to 5 min
    S->>D: pairs, reads what it is
    S-->>P: 201: node, devices, name_conflict
    loop each new light that supports it, up to 5 attempts
        P->>S: set_fade 0.5 s
        S-->>P: 202, or 404 if not listed yet
    end
    S-->>P: event stream: the new devices
```

- **7 minutes** is longer than the server's own limit (5 minutes to look for the device and one more to finish), so the
  phone always hears the server's answer.
- **Leaving doesn't cancel it.** The request has reached the server, which goes on. The same is true when the connection
  drops: the message says to check the list before trying again.
- **The fade.** Lights that let it be set get half a second, because many come without any and switch harshly. Right
  after pairing the server may not list the device yet: a 404 is retried every 500 ms. If it fails, the light has been
  added all the same and nothing is said.

## Names

The name has 1 to 60 characters. If the product has several devices they become "name 1", "name 2" and so on, which is
why the limit is lower than the 64 for renaming. A name already taken **doesn't fail** the pairing: the devices are added
without it, and the app says so.

## Errors

| Answer | Message |
|---|---|
| 404 | no device answered: check that it is on, near the server and in pairing mode |
| 400, 422 | the code is wrong, or the device was refused |
| 504 | it took too long |
| connection lost | it may still be added: check the list first |
| 201 with no devices | added, but of a kind not supported yet |
