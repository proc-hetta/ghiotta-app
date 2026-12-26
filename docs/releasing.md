<img src="assets/logo.svg" align="right" width="72" alt="">

# Releasing

[← Documentation](README.md) · code: [ci.yml](../.github/workflows/ci.yml), [release.yml](../.github/workflows/release.yml)

```sh
git tag v1.2.0+7
git push origin v1.2.0+7
```

The rest happens on GitHub:

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontFamily":"sans-serif","primaryColor":"#141414","primaryTextColor":"#F6F1E7","primaryBorderColor":"#FF0033","lineColor":"#857D70","textColor":"#857D70","titleColor":"#857D70","secondaryColor":"#2E2B27","tertiaryColor":"#2E2B27","nodeTextColor":"#F6F1E7","clusterBkg":"#FFCC331A","clusterBorder":"#857D70","edgeLabelBackground":"#2E2B27","actorBkg":"#141414","actorTextColor":"#F6F1E7","actorBorder":"#FF0033","actorLineColor":"#857D70","signalColor":"#857D70","signalTextColor":"#857D70","labelBoxBkgColor":"#2E2B27","labelBoxBorderColor":"#FF0033","labelTextColor":"#F6F1E7","loopTextColor":"#857D70","noteBkgColor":"#2E2B27","noteTextColor":"#F6F1E7","noteBorderColor":"#FFCC33","sequenceNumberColor":"#F6F1E7","activationBkgColor":"#FF0033","transitionLabelColor":"#F6F1E7","transitionColor":"#857D70","specialStateColor":"#FF0033","classText":"#F6F1E7"}}}%%
flowchart TD
    push(["Push to a branch"]) --> ci
    tag(["Push of a tag"]) --> v{"Like vX.Y.Z+N?"}
    v -->|no| wrong(["Stop"])
    v -->|yes| ci
    subgraph ci["CI"]
        f["format"] --> g["generate code"] --> a["analyze"] --> t["test"]
    end
    ci -->|"only for tags"| k["Restore the key<br/>from the secrets"]
    k --> b["Build the APK<br/>arm64 and arm"]
    b --> d["Delete the key"]
    d --> s{"Signed with<br/>the expected key?"}
    s -->|no| stop(["Stop"])
    s -->|yes| rel["GitHub release<br/>ghiotta-X.Y.Z-N.apk"]
```

## Versions

The version is the tag's; the one in `pubspec.yaml` only counts for local builds. `v1.2.0+7` is version 1.2.0, build 7.

**The build number never starts over**: after `v1.0.0+2` comes `v1.0.1+3`, not `v1.0.1+1`. Android looks only at that
number, and refuses to install a lower one over a higher one. The workflow checks the shape of the tag, not that the
number has grown.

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

- [ ] The build number is one more than the last release's
- [ ] CI is green on the commit to release
- [ ] Tried on a real phone: first connection, switching, coming back from the background
- [ ] If the server's API changed, the server at home is already updated
- [ ] The certificate authority in the app is still [the right one](tokens-and-security.md#the-certificate-authority)
