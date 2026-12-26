<img src="assets/logo.svg" align="right" width="72" alt="">

# Presets

[← Documentation](README.md) · code: [lib/blocs/presets.dart](../lib/blocs/presets.dart), [lib/blocs/edit_preset.dart](../lib/blocs/edit_preset.dart),
[lib/widgets/preset_sheet.dart](../lib/widgets/preset_sheet.dart)

A preset is a snapshot of some devices, such as "Evening". An admin sets the devices as they like and saves; from then
on anyone can bring them back with a tap.

## Saving

The app sends the **ids of the devices, not their states**. The server freezes the states it knows at that moment, so what is
saved is what the devices report, not what this phone last saw.

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
sequenceDiagram
    autonumber
    participant A as Admin
    participant P as App
    participant S as Server
    A->>A: sets the devices as they should be
    A->>P: New preset: name, choice of devices
    P->>S: POST /presets {"name", "devices": ["5:1", "7:1"]}
    S->>S: freezes their current states
    S-->>P: 201
    S-->>P: event stream: preset
```

Not every device can be saved. `hasSavableState` and `canBeSaved` follow the server's rules, so that the user finds out
before sending:

| Kind | Can be saved when |
|---|---|
| light, switch | it is known whether it is on |
| blind | position or tilt is known |
| thermostat | off, or its mode is known |
| fan | off, or its speed is known |
| sensor | never: there is nothing to restore |
| any | only while online: an offline device's state may be old |

## Updating

"Update" opens the same page with the preset's devices chosen. Saving freezes **all of them again** as they are now; the
server has no way to add one device and leave the others as saved.

A device of the preset that is offline stays in the list, chosen, and prevents saving until it is left out. Hiding it
would have silently dropped it from the preset.

Renaming, from the sheet, doesn't touch the saved states.

## Applying

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
sequenceDiagram
    autonumber
    participant U as User
    participant B as PresetsBloc
    participant S as Server
    U->>B: tap
    B->>S: POST /presets/3/apply (waits up to 2 min)
    par every device at once
        S->>S: lamp: colour, then brightness
    and
        S->>S: blind: position, then tilt
    end
    S-->>B: 200, one result per device
    alt all followed
        B-->>U: "Evening applied"
    else some didn't
        B-->>U: "Evening applied, but these didn't respond: …"
    end
```

- **200 doesn't mean that everything worked.** The results have to be read one by one.
- A preset being applied can't be applied again until it ends. Others can.
- Two minutes are enough for several commands per device, each with up to 10 seconds on the server.

## How it is shown

- **The circle** has the colours of the lamps that the preset switches on, blended into a gradient. Without any, it is a
  palette icon.
- **The sheet** lists each device as the preset leaves it. It reuses the device widgets: `PresetEntry.of(device)` builds
  the state that the device would have.
- Thermostats are the exception: the preset saves what they are *set to*, so the sheet shows mode and temperatures rather
  than "Heating".

## Errors

| Answer | Message |
|---|---|
| 409 | the name is taken |
| 404 | the preset, or one of its devices, no longer exists |
| 422 | a chosen device can't be saved right now |
