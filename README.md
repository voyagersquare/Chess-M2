# Chess M2

Offline Android chess application built for **Honor X8 (Android 14 / ARM64)** powered by the official **Stockfish 19** (`SFNNv16 NNUE`, universal ARM64 binary, GPL-3.0).

Inspired by **Chess.com** and **Lichess** — with zero ads, zero paywalls, and no account required.

## Key Features

- **Real Official Stockfish 19 (`sf_19`)**: Embedded natively as `libstockfish.so` (`jniLibs/arm64-v8a`) with `UCI_ShowWDL`, `MultiPV` (Top 3 lines), `UCI_LimitStrength` + `UCI_Elo` (1320–3190), Beginner levels (400–1300), **MAX 3650+**, and `UCI_Chess960`.
- **Honor X8 / Android 14 Ready**: Edge-to-edge dark emerald slate Material 3 UI, 90Hz SVG vector pieces (**Staunton/cburnett** & **Merida**), portrait & landscape split layouts, configurable CPU Threads (1–4) and Hash (16–128 MB).
- **Free Live Coach & Instant Blunder Alerts**: Real-time evaluation bar, WDL probabilities, move classifications (`!!`, `★`, `✓`, `?!`, `?`, `??`), tactical motive badges (material, center, king safety, hanging pieces, passed pawns), and board arrow hints.
- **Post-Game Accuracy & Interactive Replay**: Full Stockfish 19 review pass, Lichess-style accuracy %, interactive evaluation chart, turning points, auto-play replay (`|<`, `<`, `>`, `>|`).
- **Training Modes**:
  - **Tactical Puzzles** (24 verified mates, forks, pins, smothered/Arabian/back-rank mates, promotions)
  - **Timed Puzzle Rush** (3-minute, 3-strike race against the clock)
  - **Board Vision** coordinate speed trainer (30s/60s)
  - **Opening Explorer** (24 ECO openings with WDL stats & HR/EN plans)
- **Local Multiplayer & Chess960**: Pass-and-Play (optional face-to-face piece rotation) and true Scharnagl Fischer Random (#0–#959).
- **FEN & PGN Import/Export + Local History**: Auto-saved game archive, clipboard/Android Share PGN export.
- **Audio & Themes**: Offline synthesized `SoundPool` chess SFX, haptics, 5 board themes, coordinate toggle, Croatian (HR) & English (EN) UI.

## Building from Source

```bash
# 1. Fetch official Stockfish 19 ARM64 binary (~77 MB download)
./scripts/fetch_stockfish19.sh

# 2. Run unit tests (chess rules, Perft, PGN, coach, puzzle validation)
flutter test

# 3. Build release ARM64 APK for Honor X8 / Android 14
flutter build apk --release --target-platform android-arm64
```

The APK will be generated at:
`build/app/outputs/flutter-apk/app-release.apk`

## License & Attribution

- **Stockfish 19** is licensed under **GNU GPL-3.0** (`assets/licenses/STOCKFISH_GPL3.txt`). Official release: https://github.com/official-stockfish/Stockfish/releases/tag/sf_19
- **cburnett** & **Merida** SVG chess pieces sourced from Lichess open assets.
