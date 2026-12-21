<img src="assets/logo.png" align="right" width="72" alt="">

# Devices

[← Documentation](README.md) · code: [lib/pages/dashboard/smart_devices.dart](../lib/pages/dashboard/smart_devices.dart),
[lib/blocs/smart_devices.dart](../lib/blocs/smart_devices.dart),
[lib/widgets/smart_device_controls](../lib/widgets/smart_device_controls)

In the code they are *smart devices*, to tell them from the *authorized devices*, which are phones.

## What a device is

A device is one endpoint of a Matter node, with an id such as `5:1`: endpoint 1 of node 5. A socket strip is one node
with several devices, one per socket.

| `kind` | Shown as | `subtype` changes it to |
|---|---|---|
| `light` | Light | |
| `relay` | Switch | `plug`: Plug |
| `cover` | Blind | |
| `thermostat` | Thermostat | `air_conditioner`: Air conditioner |
| `fan` | Fan | |
| `sensor` | by what it measures: door or window, leak, motion, thermometer, humidity, light, barometer | |
| anything newer | Device | |

A device without a name is shown as its kind and id, such as "Light 5:1". The list is ordered by name, unnamed ones last.

## The list

Each row has an icon on the colour of the lamp's light, the name, the state in a few words, and a switch if the device
can be switched. The switch follows its actions, not its kind: some thermostats have one too. A tap on the row opens the
sheet with all the controls.

## The controls

**The server decides what a device can do.** Each state lists the supported `actions`, and the sheet shows the controls
of those actions and no others. The app has no table of models or brands.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
flowchart LR
    st["DeviceState<br/>actions: on, off,<br/>set_brightness,<br/>set_color_hs"] --> c{"for each control:<br/>is its action listed?"}
    c -->|yes| show["Shown"]
    c -->|no| hide["Not built"]
    show --> on{"online?"}
    on -->|yes| use["Usable"]
    on -->|no| dim["Dimmed, not usable"]
```

| Control | Action | Notes |
|---|---|---|
| Switch | `on`, `off` | never `toggle`: two phones toggling together would cancel out |
| Brightness | `set_brightness` | 1–100 %, switches on too. 0 doesn't exist: that is `off` |
| White | `set_color_temperature` | within the lamp's own range, sent in tens of kelvin |
| Colour, Saturation | `set_color_hs`, or `set_color_xy` | see [Algorithms](algorithms.md#choosing-a-colour) |
| Effects | `set_color_loop`, `trigger_effect` | colour cycle, blink, breathe. A running cycle has a badge on the icon |
| Open, Stop, Close | `open`, `stop`, `close` | |
| Position, Tilt | `set_position`, `set_tilt` | per cent *open*. The slider shows where the blind is going |
| Mode, Heat to, Cool to | `set_mode`, `set_heating_setpoint`, `set_cooling_setpoint` | only the modes the device offers; steps of 0.5 °C |
| Fan | `set_fan_mode` | only the modes the device offers |
| Turn on for | `on_for` | 5, 15, 30 or 60 minutes |
| After a power cut | `set_power_on_behavior` | shown to admins |
| Identify | `identify` | blinks or beeps for 10 seconds |

**"Turn on for"** isn't part of the device's state: the server can't tell that a timer is running. The sheet remembers
the one it started until the device is switched off or the sheet is closed.

"After a power cut" is hidden from non-admins as a matter of taste: to the server it is an ordinary action.

## Sending commands

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
sequenceDiagram
    autonumber
    participant UI as Sheet
    participant B as SmartDevicesBloc
    participant S as Server
    UI->>UI: slider released
    UI->>B: actionRequested(setBrightness 60)
    B->>S: POST /devices/5:1/actions
    S-->>B: 202: accepted, not yet done
    S-->>B: event stream: brightness 60
    B-->>UI: new state
    UI->>UI: the slider lets go of the chosen value
```

Sliders send one command, when released. Switches have [an algorithm of their own](algorithms.md#switching-a-device).

A failure never changes the state shown. It becomes a message, in the sheet if open or at the bottom of the list.

## Renaming and removing

Both are for admins. A name has 1 to 64 characters and must be unique.

**Removing acts on the whole node.** Matter can't remove one endpoint, so the confirmation lists the other devices that
go with it. They also leave the presets, and presets left empty are deleted.

| Situation | What the user is told |
|---|---|
| the device is offline | it won't know that it was removed: reset it before adding it again |
| it doesn't answer in time (504) | the server goes on without it; it should leave the list shortly, then reset it |
| any other failure | try again |
