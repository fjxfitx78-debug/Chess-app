# ASHLOK Chess Lab

An independent, Android-first chess studio built with Flutter. The goal is a serious analysis and training workspace with touch-first board interaction, local game history, multi-engine analysis, and explainable hybrid move ranking.

> This project is not affiliated with, endorsed by, or a fork of Lichess. It uses open-source packages from the Lichess ecosystem where their licences permit, with attribution.

## Current milestone

- Flutter mobile app shell with Analyze / Train / Library / Profile areas.
- Chessground board widget and Dartchess rules engine.
- Tap/drag legal move interaction, undo, reset, check/checkmate state, and FEN loading.
- Local device persistence for saved positions.
- Dart hybrid orchestration contract: concurrent adapter analysis, legality filtering, candidate pooling/deduplication, Stockfish root-move verification via UCI `searchmoves`, and ranked output.
- Native Stockfish 19 light-engine adapter using `multistockfish`.
- GitHub Actions workflow for formatting, static analysis, tests, and release APK build.

This is an early native-app milestone, not a complete Lichess-scale platform. Online matchmaking, accounts, tournaments, cloud studies, a puzzle corpus, opening explorer, tablebases, broadcasts, and full game review are planned modules, not claimed as implemented.

## Run on Android

Install Flutter stable and Android SDK, then:

```bash
flutter create --platforms=android --org dev.ashlok --project-name ashlok_chess .
flutter pub get
flutter run
```

Build a release APK:

```bash
flutter build apk --release
```

## Hybrid engine design

`lib/engine/hybrid_orchestrator.dart` ports the supplied Python orchestration design into Dart:

1. Configured engine adapters analyse the same immutable position.
2. Candidate moves are checked against the legal move set and deduplicated by UCI.
3. Candidate provenance is retained.
4. Stockfish performs a second verification search restricted to pooled moves using UCI `searchmoves`.
5. Verified scores rank the candidates.

Stockfish is wired through `multistockfish`. The Sunfish and neural/LC0 adapter slots are injectable but are not yet connected to active engine implementations. LC0 also requires compatible neural weights; none are bundled. The app currently runs Stockfish-only hybrid orchestration until those adapters are implemented and tested. No engine is faked or silently substituted.

## Research references

The Lichess GitHub organization contains many separate repositories, not one monolith. The research pass enumerated the public organization repositories and inspected the core mobile, board, rules, engine, analysis, openings, and API projects.

- `lichess-org/mobile`: Flutter app architecture, state/data patterns, engine integration and testing practices.
- `lichess-org/flutter-chessground`: mobile board rendering, tap/drag, promotion, premoves, annotations and board themes. It intentionally contains no chess rules.
- `lichess-org/dartchess`: immutable positions, legal moves, FEN/SAN, PGN and variants.
- `lichess-org/dart-multistockfish`: native Stockfish 19 / Fairy-Stockfish bindings for Android and iOS.
- `lichess-org/dart-lc0`: Leela Chess Zero Flutter bindings; requires compatible weights.
- `lichess-org/fishnet`: distributed Stockfish analysis architecture.
- `lichess-org/lila-openingexplorer`, `lila-tablebase`, `chess-openings`, and `api`: references for future data modules.

## Licensing and attribution

Chessground is GPL-3.0-or-later. The selected Dart chess and engine packages are GPL-family projects. This app is therefore released under GPL-3.0-or-later for this dependency set. Review upstream licences and bundled engine notices before redistributing builds.

- https://github.com/lichess-org/flutter-chessground
- https://github.com/lichess-org/dartchess
- https://github.com/lichess-org/dart-multistockfish
- https://github.com/lichess-org/dart-lc0
- https://github.com/lichess-org/mobile

No Lichess server code, user data, logo, or service credentials are included.

## Roadmap

1. Add UCI lifecycle/cancellation, promotion and castling edge-case tests.
2. Implement and test LC0 adapter plus optional downloadable weights.
3. Implement a real Sunfish adapter and engine disagreement reporting.
4. Add PGN import/export, move tree, annotations and game review classifications.
5. Add SQLite game/journal storage, backup/restore and legacy journal migration.
6. Add puzzles with spaced repetition, opening explorer, tablebases and study chapters.
7. Add optional online play/API modules.
8. Add accessibility, localization, performance profiling and device testing.

## Verification status

The authoring environment used for this commit does not have Flutter/Dart installed. The GitHub Actions workflow is the next verification gate; do not treat an APK as built until that workflow succeeds.