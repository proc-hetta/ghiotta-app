<img src="assets/logo.png" align="right" width="72" alt="">

# Releasing

[← Documentation](README.md) · code: [ci.yml](../.github/workflows/ci.yml), [release.yml](../.github/workflows/release.yml)

```sh
git tag v1.2.0
git push origin v1.2.0
```

The rest happens on GitHub:

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#14124A","primaryTextColor":"#FAFAFF","primaryBorderColor":"#9B63FF","lineColor":"#8A63F0","textColor":"#8A63F0","titleColor":"#8A63F0","secondaryColor":"#2A1F6B","tertiaryColor":"#2A1F6B","nodeTextColor":"#FAFAFF","clusterBkg":"#7D4BFF1A","clusterBorder":"#8A63F0","edgeLabelBackground":"#2A1F6B","actorBkg":"#14124A","actorTextColor":"#FAFAFF","actorBorder":"#9B63FF","actorLineColor":"#8A63F0","signalColor":"#8A63F0","signalTextColor":"#8A63F0","labelBoxBkgColor":"#2A1F6B","labelBoxBorderColor":"#9B63FF","labelTextColor":"#FAFAFF","loopTextColor":"#8A63F0","noteBkgColor":"#2A1F6B","noteTextColor":"#FAFAFF","noteBorderColor":"#BE64FF","sequenceNumberColor":"#FAFAFF","activationBkgColor":"#7D4BFF","transitionLabelColor":"#FAFAFF","transitionColor":"#8A63F0","specialStateColor":"#BE64FF","classText":"#FAFAFF"}}}%%
flowchart TD
    push(["Push to a branch"]) --> ci
    tag(["Push of a tag vX.Y.Z"]) --> ci
    subgraph ci["CI"]
        f["format"] --> g["generate code"] --> a["analyze"] --> t["test"]
    end
    ci -->|"only for tags"| v["Version from the tag"]
    v --> k["Restore the key<br/>from the secrets"]
    k --> b["Build the APK<br/>arm64 and arm"]
    b --> d["Delete the key"]
    d --> s{"Signed with<br/>the expected key?"}
    s -->|no| stop(["Stop"])
    s -->|yes| rel["GitHub release<br/>ghiotta-X.Y.Z.apk"]
```

## Versions

The version is the tag's; the one in `pubspec.yaml` only counts for local builds. Android wants a build number that
always grows:

> build number = major × 10000 + minor × 100 + patch

`v1.2.3` is 10203. Minor and patch stop at 99, and the workflow refuses more: `v1.0.100` would be the same as `v1.1.0`.

## The signing key

Android installs an update only if it is signed with the same key as the app already there. **Losing the key means
uninstalling the app from every phone**, and authorizing them all again.

| | |
|---|---|
| Alias | `ghiotta` |
| Certificate, SHA-256 | `a8e13eea906322430bb255209157b264a8984c82fc5ac3b3f53737b630cb54da` |
| Secrets on GitHub | `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD` |

GitHub's secrets can't be read back, so they aren't a backup: keep a copy of the keystore and of its password elsewhere,
in two places. Neither may ever enter the repository.

The workflow compares the signature with the value above *before* publishing. If the key were ever replaced on purpose,
the value in `release.yml` must change too.

## Installing

Download the APK from the release page with the phone, open it, and allow the browser to install apps. For an update do
the same: tokens and server stay. If Android says that the app isn't compatible with the one installed, that one was
signed with another key, usually a development build: uninstall it first.

## Building locally

Create `android/key.properties`, which Git ignores:

```properties
storeFile=/path/to/release.jks
storePassword=…
keyAlias=ghiotta
keyPassword=…
```

```sh
flutter build apk --release
```

Without that file the APK comes out **unsigned** and can't be installed. That is on purpose: signed with the debug key it
would work, until the first official update.

## Before a tag

- [ ] CI is green on the commit to release
- [ ] Tried on a real phone: first connection, switching, coming back from the background
- [ ] If the server's API changed, the server at home is already updated
- [ ] The certificate authority in the app is still [the right one](tokens-and-security.md#the-certificate-authority)
