<img src="assets/logo.svg" align="right" width="72" alt="">

# Glossary

[← Documentation](README.md)

## Project

| Term | Meaning |
|---|---|
| **Authorized device** | a phone, tablet or panel with a registered token. "User" in the app |
| **Smart device** | a lamp, a blind, a sensor… "Device" in the app |
| **Token** | the random UUID by which a server recognizes a phone |
| **Server id** | the UUID by which phones recognize a server, wherever it is |
| **Remembered server** | the last that accepted this phone |
| **Pin** | the host at which a server that uses HTTPS is trusted, and nowhere else |
| **Check** | the request that asks the server whether it accepts the token |
| **Feed** | devices, presets and connection notices, as the event stream left them |
| **Preset** | the saved state of some devices |
| **Action** | something a device can be asked to do |
| **Self** | this phone, as the server knows it |

## Matter

| Term | Meaning |
|---|---|
| **Matter** | the standard spoken by the devices. The app never speaks it: the server does |
| **Node** | a Matter product, once paired |
| **Endpoint** | a part of a node. For the app each one is a device |
| **Commissioning** | pairing a product with the home |
| **Pairing code** | the QR code or number that allows it |
| **matterjs-server** | the program through which ghiotta-server reaches the devices |
| **Thread** | the low-power radio network some devices use |
| **Mired** | a million divided by kelvin: the unit in which lamps count the warmth of white |
| **xy** | coordinates of a colour in the CIE 1931 diagram |

## Network

| Term | Meaning |
|---|---|
| **mDNS, DNS-SD** | names and services announced on the local network, without a central server. Also Bonjour, Avahi |
| **TXT record** | the keys and values that come with an announcement |
| **SSE** | server-sent events: an HTTP answer that never ends, one event after another |
| **CA** | certificate authority: who signs certificates |
| **Traefik** | the reverse proxy that adds HTTPS in front of the server |

## Flutter

| Term | Meaning |
|---|---|
| **Bloc** | an object that receives events and emits states |
| **Emitter** | what a handler emits states with; it is "done" when the handler was cancelled |
| **Transformer** | how a bloc treats events of the same type that overlap |
| **Repository** | an object that owns something outside the app |
| **BehaviorSubject** | a stream that remembers its last value and gives it to new listeners |
| **Sheet** | the panel that comes up from the bottom |
| **FAB** | the floating button |
