# ASHLOK Chess Lab

A local-first chess analysis and training workspace with a responsive board, PGN/FEN support, a FastAPI engine service, a hybrid UCI orchestration layer, a local game library, and a journal importer.

## Source bundle

The complete project source is packaged at [`releases/ashlok-chess-lab-source.zip`](releases/ashlok-chess-lab-source.zip). Download and extract that archive to obtain the full folder structure, setup instructions, tests, and licence notices.

## Important engine note

The empty target repository and supplied project brief did not contain the original `HybridOrchestrator` source file. The bundle therefore includes a clearly documented compatibility implementation based on the described candidate-pooling and Stockfish-reference re-scoring design. It is not represented as the missing original implementation. The Stockfish, Sunfish, and optional neural engines run as separately configured UCI processes; no engine source is copied into this repository.

## Status

JavaScript syntax and Python compilation checks passed in the build environment. Dependency-backed unit tests and the production Vite build remain to be run in an environment with package registry access. See `INVENTORY.md`, `ARCHITECTURE.md`, `LICENSES.md`, and `docs/ENGINE_CONTRACT.md` in the archive.

## License

GPL-3.0-or-later. Third-party engine licences and attribution notes are recorded in `LICENSES.md` in the source archive.
