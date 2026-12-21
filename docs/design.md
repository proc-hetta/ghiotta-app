<img src="assets/logo.png" align="right" width="72" alt="">

# Design

[← Documentation](README.md)

## Brand

<p align="center"><img src="assets/logo.png" width="160" alt="The icon: a white house with arrows entering from the left, violet waves above the roof, and a violet i as its door"></p>

A house open on the left, where two arrows come in; waves above the roof for the wireless network; and an "i" as its
door, which is also a person at home.

| Colour | Value | Use |
|---|---|---|
| <img src="assets/00022b.svg" width="16" alt=""> Night | `#00022B` | background of the icon and the splash screen |
| <img src="assets/fafaff.svg" width="16" alt=""> White | `#FAFAFF` | the house |
| <img src="assets/be64ff.svg" width="16" alt=""> Orchid | `#BE64FF` | top of the gradient |
| <img src="assets/7d4bff.svg" width="16" alt=""> Violet | `#7D4BFF` | bottom of the gradient |

The gradient runs from top to bottom, on the waves and the "i" only.

## Icon and splash screen

| Platform | Files | Notes |
|---|---|---|
| Android 8+ | `mipmap-anydpi-v26/ic_launcher.xml` | adaptive: foreground over `brand_background`, within the safe zone since every launcher cuts its own shape |
| Android 13+ | the same, `monochrome` | tinted by the system for themed icons |
| Android, older | `mipmap-*/ic_launcher.png` | |
| Android 12+ splash | `windowSplashScreen*` in the styles | drawn by the system: background and icon |
| Android, older splash | `launch_background.xml`, `drawable-xxhdpi/splash.png` | |
| iOS | `AppIcon.appiconset`, `LaunchImage`, `LaunchScreen.storyboard` | square and opaque: the system rounds it |

The splash screen is dark in both themes, like the icon.

## The app's theme

Inside, the app uses Material 3 with colours derived from a **green** seed, light or dark as the system says. It doesn't
use the brand's violet. The colours come from two `ColorScheme.fromSeed` calls in [lib/app.dart](../lib/app.dart);
widgets only use roles such as `primaryContainer`, so changing the seed changes everything.

The rest of the colour on screen belongs to the lamps: see
[Algorithms](algorithms.md#showing-a-lights-colour).

## Patterns

| Pattern | Where |
|---|---|
| Tap for the main action, sheet for the rest | preset: tap applies, ⋮ opens. Device: switch acts, tap opens |
| One floating button per tab, for adding | admins only |
| Confirmation for what can't be undone | deleting, removing, acting on oneself |
| What can't be done isn't shown; what can't be done *now* is dimmed | missing actions against offline devices |
| Errors where the user is looking | in the sheet if open, else at the bottom |
| No long press | nothing would reveal it |

Pages must fit a small phone in Italian, whose texts are longer; tests check it.

## Texts

English and Italian, in [lib/i18n](../lib/i18n). [slang](https://pub.dev/packages/slang) turns them into typed code, so a
missing text or parameter doesn't compile. The language is the phone's; English for all others.

- Texts speak of what the user sees: *Users* and *Devices*, not authorized and smart devices.
- Errors say what to do next, not what went wrong inside.
- Numbers follow the language: 21.5 °C, 21,5 °C.
- iOS's permission messages are apart, in `ios/Runner/*.lproj/InfoPlist.strings`.

## Diagrams in these pages

They use the brand's colours through the `%%{init…}%%` line that begins each one, chosen to be readable on GitHub's light
and dark themes. Copy the line into new diagrams, and use `participant` rather than `actor`, whose name would be white
on white.
