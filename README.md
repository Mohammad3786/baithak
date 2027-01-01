# Baithak (बैठक)

A calm, offline-first Flutter home for **Ludo**, **Carrom**, **Chess**, and **Snakes & Ladders**.

## Download Android APK

- **[Download `baithak-v1.0.0.apk`](https://github.com/Mohammad3786/baithak/raw/main/releases/baithak-v1.0.0.apk)** (52.6 MB · Android 7.0+ / targets API 36 · zero internet permissions)
- **SHA-256**: `6bb5f15148e394c90aa434f3e79e1d89c6df73a78fc6d15ff1233ef494f9e0b8`

> Signed with a debug key for direct sideloading and testing.

- **Fair dice**: backed by `Random.secure()`, persisted *before* display, with an inspectable **Dice History** distribution screen.
- **No ads, no accounts, no tracking, no internet permission**: Android manifest omits `INTERNET` completely; all data stays on the device.
- **Editorial craft**: warm ivory light theme & espresso-charcoal dark theme, single terracotta accent, bundled serif/sans/Devanagari fonts (`Newsreader`, `Plus Jakarta Sans`, `Noto Sans Devanagari`), and offline wood/dice/carrom sound effects.
- **Accessible**: color + shape tokens (circle, diamond, triangle, square), large touch targets, reduced-motion setting, English & Hindi at launch.

## Games Included

| Game | Players | Highlights |
|---|---|---|
| **Ludo** | 2, 3, 4, or 2 v 2 | Classic & Quick modes, 6 to leave base, three-6s forfeit, safe star squares, 3 bot levels |
| **Carrom** | 2 or 2 v 2 | Fixed-timestep 2D rigid-body physics, Classic (Queen + cover) & Freestyle points, foul coin return, 3 bot levels |
| **Chess** | 2 | Full FIDE rules (`chess` BSD/MIT + `crisp_chess_engine` MIT), clocks & untimed, hints, undo, auto-flip board, 5 bot levels |
| **Snakes & Ladders** | 2 to 4 | 100-square fixed board, exact roll to finish, pure fair dice |

## Project Structure

- `packages/game_core/` — Pure Dart game rules, physics, fair dice, bots, and unit/`perft`/uniformity tests.
- `lib/theme/` — Warm Ivory & Charcoal design tokens.
- `lib/l10n/` — Complete English & Hindi translations.
- `lib/storage/` — Local-only persistence (autosave, history, stats, settings, reset).
- `lib/screens/` — Home, Setup, Stats, Settings, and all four interactive game boards.
- `assets/` — Offline fonts and procedural audio effects.

## Running Tests & Building

```bash
# Pure Dart rules, physics, perft, and dice uniformity tests
cd packages/game_core && dart test

# Flutter widget test
flutter test

# Android release APK (targets API 36, no INTERNET permission)
flutter build apk --release

# Web release build
flutter build web --release
```
