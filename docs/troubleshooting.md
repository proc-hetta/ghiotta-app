<img src="assets/logo.png" align="right" width="72" alt="">

# Troubleshooting

[← Documentation](README.md)

## It never stops searching

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
flowchart TD
    s(["Searching…"]) --> w{"Phone on the home<br/>Wi-Fi? No VPN,<br/>no guest network?"}
    w -->|no| w1["Connect it there"]
    w -->|yes| p{"iOS: local network<br/>allowed in the settings?"}
    p -->|no| p1["Allow it"]
    p -->|"yes, or Android"| m{"Is the server announced?<br/>(avahi-browse)"}
    m -->|no| m1["Server side: Avahi running?<br/>GHIOTTA_MDNS_ENABLED?<br/>D-Bus socket mounted?"]
    m -->|yes| a{"Does its address answer<br/>from the phone's browser?"}
    a -->|no| a1["Firewall, wrong port,<br/>Wi-Fi client isolation"]
    a -->|yes| h{"scheme = https?"}
    h -->|yes| h1["Certificate: right name,<br/>authority known to the app?"]
    h -->|no| h2["Was it https before?<br/>Then the pin ignores it"]
```

In the browser, `…/api/v1/devices` answering 401 is good news: the server is there.

The same page also covers a server that was found but doesn't answer as expected. A debug build tells which: look for
`mDNS resolved` and for the request that follows.

## From what you see

| What you see | Likely cause | What to do |
|---|---|---|
| "Local network access needed" | the Android permission was refused | tap Allow; if nothing is asked, the settings open |
| the QR code, on a phone that worked | disabled or deleted; the server has a new id or database; it moved to HTTPS; the app was reinstalled | look at the Users tab of an admin; if the phone is disabled, enable it, else scan the code |
| the QR code stays after scanning | the admin's phone is connected to another server | compare the servers; the code is worth only for the one that shows it |
| "This name or this device is already registered" | the name is in use, or the phone is in the list, perhaps disabled | change the name, or look for it in the list |
| "Connection lost, retrying…" | server off, Wi-Fi changed, a proxy that closes the stream | it reconnects by itself; if it comes back every minute, raise the proxy's timeout |
| "The server can't reach the devices right now" | matterjs-server is down or restarting | server side |
| no add button and no Users tab | this phone isn't an admin | another admin can change it; it shows within 30 seconds |
| a device is dimmed | offline: no power, or out of range | power it |
| "… didn't respond" | the command failed or took too long | try again; the switch already shows the real state |
| a lamp without a colour control | it doesn't offer that action | nothing: the app shows what the device declares |
| the preset can't be saved | a chosen device is offline | leave it out, or bring it back |
| adding a device ends with "Connection lost" | the phone slept or changed network | the server goes on: check the list before trying again |
| "App not installed", when updating | signed with another key | [uninstall first](releasing.md#installing) |

## HTTPS

Check from a computer on the same network:

```sh
# Which certificate is served, and is it signed by the authority in the app?
openssl s_client -connect home.example:443 -servername home.example \
  -CAfile assets/ca/prochetta_root_ca.pem </dev/null | grep -E "subject|issuer|Verify"

# What the app would get: 401 is right
curl --cacert assets/ca/prochetta_root_ca.pem https://home.example/api/v1/authorized-devices/self -i
```

| Result | Meaning |
|---|---|
| `TRAEFIK DEFAULT CERT` | Traefik has no certificate for that name: check the router's rule and the resolver |
| `unable to verify the first certificate` | the intermediate certificate isn't sent, or the authority is another one |
| certificate for another name | `GHIOTTA_MDNS_HOST` and the certificate differ |
| 404 | Traefik doesn't route `/api` to the server |
| 401 | all is well |

## Starting over on a phone

On Android, clear the app's data in the settings: server, pin and tokens go, and the phone shows a new QR code. Delete
the old entry from the users. On iOS the tokens survive in the Keychain even if the app is deleted, which is harmless.

## Reading the logs

Only debug builds have them: `flutter run`, or `flutter logs` with the app already open. They show each request with its
status, each event and state of the blocs, and what discovery finds. Tokens and codes aren't there.
