<img src="assets/logo.png" align="right" width="72" alt="">

# Navigation

[← Documentation](README.md) · code: [lib/router.dart](../lib/router.dart), [lib/pages/root_wrapper.dart](../lib/pages/root_wrapper.dart),
[lib/widgets/closing.dart](../lib/widgets/closing.dart)

## Routes

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
flowchart TD
    root["RootWrapper<br/><i>declarative: follows the session</i>"]
    root --> con["Connecting"]
    root --> den["NetworkDenied"]
    root --> una["Unauthorized<br/>QR code"]
    root --> main["MainStack"]
    main --> dash["DashboardWrapper<br/><i>tabs</i>"]
    main --> addu["AddAuthorizedDevice<br/>admin"]
    main --> addd["AddSmartDevice<br/>admin"]
    main --> edit["EditPreset<br/>admin"]
    dash --> pre["Presets"]
    dash --> dev["SmartDevices"]
    dash --> usr["AuthorizedDevices<br/>admin"]
```

## The root follows the session

No code navigates to the dashboard or back to the QR code. `RootWrapperPage` maps the session's state to a page, and
the router does the rest:

| Session state | Page |
|---|---|
| `searching`, `connecting`, `failed` | Connecting |
| `networkDenied` | NetworkDenied |
| `unauthorized` | Unauthorized |
| `authenticated` | MainStack |

When a session ends, `MainStack` leaves the tree with everything on it: pages, sheets, dialogs and their blocs. Dialogs
are opened with `useRootNavigator: false` for this reason; on the root navigator they would outlive the session.

The Connecting page is the same for three states, so a failed attempt doesn't make it flicker. After 10 seconds it adds
a hint, and on iOS a button to the settings.

## Rights can go away at any time

An admin can demote this phone while it is showing an admin page. Two mechanisms deal with it:

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
sequenceDiagram
    autonumber
    participant S as Server
    participant B as SessionBloc
    participant L as AdminLossListener
    participant D as Dashboard
    B->>S: check, every 30 s or after a 403
    S-->>B: 200, admin: false
    B-->>L: authenticated, no longer admin
    L->>L: closes its page or sheet, and any dialog on it
    B-->>D: isAdmin changed
    D->>D: tabs built anew, from Presets
```

- **`AdminLossListener`** sits in every admin page and in the sheets with admin actions. When the user stops being an
  admin it calls `closeRoute`, which removes the dialogs above and then the page itself.
- **The dashboard's key** is the role. When it changes, the tabs are built again from the first one, because the list
  of tabs is different.

`closeRoute` is also used when what a sheet shows no longer exists, such as a device removed by someone else.

This is about comfort, not security: the server refuses admin requests from anyone else, whatever the app shows.

## Messages and buttons

The dashboard wraps its tabs in a `ScaffoldMessenger` of their own. Messages appear inside the tab, above the
navigation bar, and push the add button up instead of covering it.
