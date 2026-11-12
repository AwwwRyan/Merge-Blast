# Merge Blast

Offline block-merge puzzle game for Android (Flutter). Classic mode plus four maths
modes (Add, Subtract, Multiply, Divide), themes, stats, AdMob ads.

## Project layout

| Path | What |
|---|---|
| `packages/engine/` | Pure-Dart game engine (rules, scoring, difficulty director), unit-tested, no Flutter imports |
| `packages/engine/lib/src/config/difficulty_config.dart` | All difficulty weights and thresholds |
| `packages/engine/tool/simulate.dart` | Difficulty simulator (`dart run tool/simulate.dart`) |
| `lib/` | Flutter app: screens, widgets, Riverpod state, services (ads, audio, storage, analytics) |
| `lib/config/ad_config.dart` | AdMob ad unit IDs (Google test IDs until release) |
| `assets/` | Font, sound effects, music (licences alongside; see `CREDITS.md`) |
| `tool/make_icons.py` | Generates the app icon and store graphics |
| `fastlane/metadata/` | Play Store listing text and graphics |
| `site/` | Website + privacy policy + app-ads.txt for GitHub Pages |

## Run and test

```
flutter run
flutter test
cd packages/engine && dart test
```

## Release build

Release signing reads `android/key.properties` (not in git) which points to the upload
keystore kept outside the repo. Then:

```
flutter build appbundle --release
```

Output: `build/app/outputs/bundle/release/app-release.aab`.
