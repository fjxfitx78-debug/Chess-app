# ASHLOK Chess Lab

Local-first chess analysis and training app project. The current repository contains this project bootstrap only; the full application source has **not** been committed to this repository yet.

## Planned application

- Responsive, touch-friendly analysis board with legal move interaction
- PGN/FEN import and export
- Local game library and chess training journal
- Legacy journal migration for `chessTrainingJournal_v1` that preserves the original browser data
- FastAPI service with SQLite persistence
- Hybrid UCI engine orchestrator: parallel candidate generation from configured engines, candidate pooling, then Stockfish reference re-scoring
- PWA shell for Android-friendly installation

## Engine status and provenance

The supplied project brief described a `HybridOrchestrator` design but did not include the original source implementation. The application bundle contains a compatibility implementation following that documented design; it is **not** claimed to be the original missing source. Stockfish and Sunfish must be installed separately as UCI engines. The neural adapter is optional and requires a UCI-compatible wrapper.

## Delivery status

A source archive was generated and checked locally, but the GitHub connector could not transfer the binary archive reliably. The malformed upload was removed. Do not assume the app source is present in this repository until the archive contents have been committed as normal source files.

The build environment passed JavaScript syntax and Python compilation checks. Dependency installation, the production frontend build, and dependency-backed tests still need to be run in an environment with package-registry access.

## Licensing

The source bundle is marked GPL-3.0-or-later. Review `LICENSES.md` before redistributing any engine integration or third-party components.
