# Baithak (बैठक)

A calm, offline-first Flutter home for **Ludo**, **Carrom**, **Chess**, and **Snakes & Ladders**.

## Download Android APK

- **[Download `baithak-v1.1.0.apk`](https://github.com/Mohammad3786/baithak/raw/main/releases/baithak-v1.1.0.apk)** (53.5 MB · Android 7.0+ / targets API 36 · zero internet permissions)
- **SHA-256**: `7e52034a95435f5a6372b0bbf7b02fd2d7097130d83e97ef7a113a186ffa0bd4`

> Signed with a debug key for direct sideloading and testing.

### What's New in v1.1.0
- **New Baithak App Logo**: Bespoke 4-tile heritage board-game icon + Android adaptive icon (`mipmap-anydpi-v26`).
- **Ludo**: Ornate double-framed yards, lane chevrons, safe stars, crowned center medallion, 3D teardrop pawn pins, corner player & dice pods on every side, and turn-board rotation.
- **Snakes & Ladders**: Festive 5-tint heritage tile grid, golden crown on 100, shaded wooden ladders, tapered illustrated snakes with scales & forked tongues, glossy tokens, and manual/auto **Turn Board**.
- **Chess**: Local **Elo rating** (starts at 1000, bot levels 450–1900), live **evaluation bar**, 3 board styles (Walnut / Classic Green / Slate), captured piece icons with material lead, scrollable SAN move tape, and sculpted Staunton pieces.
- **Carrom**: Manual & auto **Turn Board** with inverse-rotated slingshot aiming accuracy and enlarged center mandala.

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
