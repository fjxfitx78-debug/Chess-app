# Build verification

This branch exists to run the Android build workflow against the current Flutter application source.

The workflow generates the standard Android platform wrapper in its runner, resolves packages, formats Dart sources, runs static analysis and tests, then builds a release APK artifact.

The generated Android wrapper is intentionally not committed by this verification-only branch.
