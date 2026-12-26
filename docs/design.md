<img src="assets/logo.svg" align="right" width="72" alt="">

# Design

[← Documentation](README.md)

## Brand

<p align="center"><img src="assets/logo.svg" width="160" alt="The icon: on yellow, a black head with an X for an eye and a wisp on top, among four red blocks"></p>

A black head with an X for an eye and a wisp on top, among four red blocks that make room for it.

| Colour | Value | Use |
|---|---|---|
| <img src="assets/ffcc33.svg" width="16" alt=""> Yellow | `#FFCC33` | background of the icon |
| <img src="assets/ff0033.svg" width="16" alt=""> Red | `#FF0033` | the blocks |
| <img src="assets/141414.svg" width="16" alt=""> Ink | `#141414` | the head; background of the splash screen and of the dark icon |
| <img src="assets/f6f1e7.svg" width="16" alt=""> Paper | `#F6F1E7` | the head on ink |

Yellow is the main version. The one on ink is for dark places: the splash screen and iOS's dark icon.

## Icon and splash screen

Vectors wherever the system takes them: SVG on iOS and in these pages, vector drawables on Android, which doesn't read
SVG. App icons on iOS and on Android before 8 have to be PNG.

| Platform | Files | Notes |
|---|---|---|
| Android 8+ | `mipmap-anydpi-v26/ic_launcher.xml`, `drawable/ic_launcher_foreground.xml` | adaptive: foreground over `icon_background`, within the safe zone since every launcher cuts its own shape |
| Android 13+ | the same, `drawable/ic_launcher_monochrome.xml` | tinted by the system for themed icons |
| Android, older | `mipmap-*/ic_launcher.png` | |
| Android 12+ splash | `windowSplashScreen*` in the styles, `drawable/splash.xml` | drawn by the system: `splash_background` and icon |
| Android, older splash | `launch_background.xml`, `drawable/splash.xml` | |
| iOS icon | `AppIcon.appiconset` | one 1024 px image each for light, dark and tinted; square and opaque: the system scales and rounds them |
| iOS splash | `LaunchImage`, `LaunchScreen.storyboard` | |

The splash screen is dark in both themes, so as not to dazzle at night.

## The app's theme

Inside, the app uses Material 3 with colours derived from a **green** seed, light or dark as the system says. It doesn't
use the brand's colours. The colours come from two `ColorScheme.fromSeed` calls in [lib/app.dart](../lib/app.dart);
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
