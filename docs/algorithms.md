<img src="assets/logo.svg" align="right" width="72" alt="">

# Algorithms

[← Documentation](README.md)

The mechanisms that aren't obvious from reading a page of code, each with the problem it solves. The choice of the
server has its own place in [Session](session.md#which-server), that of the token in
[Tokens and security](tokens-and-security.md#which-token-goes-where).

- [The last one wins](#the-last-one-wins)
- [Switching a device](#switching-a-device)
- [Sliders that don't jump back](#sliders-that-dont-jump-back)
- [Reading the event stream](#reading-the-event-stream)
- [Choosing a colour](#choosing-a-colour)
- [Showing a light's colour](#showing-a-lights-colour)
- [Ordering devices](#ordering-devices)
- [Counting characters](#counting-characters)

## The last one wins

code: [session.dart](../lib/blocs/session.dart), [authorized_devices.dart](../lib/blocs/authorized_devices.dart)

**Problem.** Several events lead to the same request, and answers don't come back in order. `restartable()` cancels
older handlers, but only those of the *same* type of event. A slow check started by the timer could overwrite the result
of a newer one, started because the server's address changed.

**Solution.** A counter. Each run takes the next number, and before emitting looks whether it is still the latest.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
sequenceDiagram
    participant T as Timer
    participant D as Discovery
    participant B as Bloc
    participant O as Old address
    participant N as New address
    T->>B: check
    B->>O: request 1 (last = 1)
    D->>B: server found
    B->>N: request 2 (last = 2)
    N-->>B: 200, 2 is the last: authenticated
    O--xB: timeout, 1 isn't the last: dropped
```

Hiding the app simply increases the counter, which drops the check in progress.

The list of users uses the same trick: a load that began before a change must not bring the old list back.

## Switching a device

code: [smart_devices.dart](../lib/blocs/smart_devices.dart), `_onSwitchRequested`, `_settle`, `_fadeOf`

**Problem.** Between the tap and the report of the new state there is a delay. If the switch waited for it, it would feel
broken; if it followed every report, it would bounce. Moreover, some lamps lose their brightness, or ignore the command,
when switched again *during a fade*. A nervous finger is enough.

**Solution.** The wanted position is kept apart from the reported state, and each device gets **one command at a time**.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
flowchart TD
    tap(["Switch moved"]) --> want["switching[id] = position<br/>(shown at once)"]
    want --> busy{"Already busy<br/>with this device?"}
    busy -->|yes| leave(["Done: the running loop<br/>will see it"])
    busy -->|no| loop{"Position wanted<br/>≠ last one sent?"}
    loop -->|yes| send["Send on or off"]
    send --> settle["Settle: wait for<br/>the report and the fade"]
    settle --> loop
    loop -->|no| fin["Forget switching[id]:<br/>show the reported state"]
    send -->|error| err["Report the failure"] --> fin
```

Five quick taps become two commands at most: the first position, and the last if different.

**Settling** waits for both of these:

| Wait | Length |
|---|---|
| the device reports the new state | at most 5 s, then goes on anyway |
| the fade ends | `fade_seconds` if the device tells it, 1 s for other dimmable lights, none otherwise. At most 5 s, plus 300 ms of margin |

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
sequenceDiagram
    autonumber
    participant U as Finger
    participant B as Bloc
    participant L as Lamp (0.5 s fade)
    U->>B: off
    B->>L: off
    U->>B: on
    Note over B: busy: only noted
    U->>B: off
    U->>B: on
    L-->>B: reports off
    Note over B,L: waits 0.8 s for the fade
    B->>L: on (the last position)
    L-->>B: reports on
    Note over B: nothing newer: done
```

While a lamp is being switched its percentage isn't shown: the levels reported are those of the fade.

## Sliders that don't jump back

code: [value_slider.dart](../lib/widgets/smart_device_controls/value_slider.dart)

**Problem.** On release the slider sends 60 %, but for a moment the device still reports 20 %. Following the report, the
thumb would jump back and then forward again.

**Solution.** The slider holds the chosen value until the device *arrives near it*, or 4 seconds pass.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
stateDiagram-v2
    [*] --> Following: shows the device's value
    Following --> Dragging: touched
    Dragging --> Holding: released, command sent
    Holding --> Following: reported value within the tolerance
    Holding --> Following: 4 s passed
    Holding --> Dragging: touched again
```

"Near" matters, because devices round values in units of their own:

| Slider | Tolerance | Because |
|---|---|---|
| brightness, position, tilt | 1 | |
| white | 100 K | lamps count in mireds, coarser at the cold end |
| hue | 8° | rounding, and the trip through xy and back |
| saturation | 5 % | the same |
| temperatures | 0.1 °C | the step is 0.5 °C |

The timeout covers commands that were refused, and changes made meanwhile by someone else.

## Reading the event stream

code: [devices.dart](../lib/repos/devices.dart), `_events`, `_apply`

Bytes become text, then lines, then events:

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
flowchart TD
    b(["Bytes, split anywhere"]) --> u["UTF-8 decoder,<br/>keeps partial characters"]
    u --> l["Line splitter,<br/>keeps partial lines"]
    l --> k{"The line"}
    k -->|"event: …"| n["Note the name"]
    k -->|"data: …"| d["Add to the data"]
    k -->|"empty"| e{"Any data?"}
    k -->|"anything else,<br/>e.g. ': keep-alive'"| x["Skip"]
    e -->|no| r["Start over"]
    e -->|yes| j["Decode the JSON,<br/>with the name as its tag"]
    j -->|ok| y["Event"] --> r
    j -->|unreadable| w["Log it, skip it"] --> r
```

An unreadable event is skipped rather than ending the connection: a reconnection would meet it again in the snapshot,
forever.

`_apply` is a pure function from a feed and an event to the next feed. Replacing means removing the item with that id
and adding the new one; the blocs sort afterwards.

The dead connection is found by `receiveTimeout`, which for a stream counts the time between two chunks: 40 s against
the server's comment every 15 s, so that two may be lost.

## Choosing a colour

code: [light.dart](../lib/widgets/smart_device_controls/light.dart), `_ColorSliders`

Two sliders, hue and saturation; brightness is apart, as it is for the lamp.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
flowchart LR
    s(["Hue or saturation<br/>released"]) --> hs{"set_color_hs<br/>supported?"}
    hs -->|yes| a["Send hue 0–360,<br/>saturation 0–100"]
    hs -->|no| b["Convert to CIE xy"] --> c["Send set_color_xy"]
```

- **The last hue is remembered.** White and grey have none: lowering the saturation to zero would send the hue slider
  back to red, and raising it again would give another colour.
- **From white, choosing a hue sets full saturation.** The hue of a white light changes nothing, and the slider would
  seem broken.
- In white mode the sliders stand at zero saturation: the tint of warm white isn't a chosen colour.

## Showing a light's colour

code: [light_color.dart](../lib/widgets/light_color.dart) · tests:
[light_color_test.dart](../test/widgets/light_color_test.dart)

Icons, preset circles and the track of the white slider show the light as a screen colour, always at full brightness:
a dim red lamp is a red lamp.

| The lamp reports | Conversion |
|---|---|
| hue, saturation | HSV with value 1 |
| CIE 1931 xy | see below |
| kelvin | Tanner Helland's approximation of a black body, valid from 1000 to 40000 K |

From xy, with Y = 1:

1. X = x / y and Z = (1 − x − y) / y.
2. The sRGB matrix gives linear red, green and blue. Negative values, i.e. colours the screen can't show, become 0.
3. All three are divided by the highest, which gives the brightest colour of that tint.
4. The sRGB gamma curve is applied.

The way back, used for lamps without hues, undoes the gamma and applies the inverse matrix. Black has no tint, so it
becomes the D65 white point (0.3127, 0.3290).

On a coloured circle the icon is black or white, whichever can be read. A thin border keeps white lamps visible on a
white page.

## Ordering devices

By name, ignoring case, unnamed ones last; then by node and endpoint, *as numbers*, so that `10:1` comes after `9:1`.
The last step makes the order total: without it, equal names could swap places at every event.

## Counting characters

The server counts Unicode characters, while Dart's `String.length` counts UTF-16 units, where an emoji is two or more.
`isLengthWithin` counts runes, as the server does, so the app never refuses a name the server would take, nor the
opposite.
