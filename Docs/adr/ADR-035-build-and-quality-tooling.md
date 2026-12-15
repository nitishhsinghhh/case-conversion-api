# ADR-035: Standardize Native Build and Quality Tooling

- Status: Accepted
- Scope: Native C++ engine, tests, and CI

## Context

The native library is built on Linux, macOS, and Windows and must preserve one
source of truth for standard selection and quality checks.

## Decision

- Use CMake for native cross-platform builds.
- Require C++23 in CMake and CI configuration.
- Use GoogleTest for native unit tests and CTest for test discovery.
- Use Clang Format and Clang Tidy for formatting and static analysis.
- Separate build artifacts from source and avoid swapping CMake files for local runs.
- Produce platform-specific shared libraries for `.dll`, `.so`, and `.dylib`.

## Consequences

- New build scripts must call CMake with `CMAKE_CXX_STANDARD=23`.
- CI and local builds must use compatible compilers.
- Generated build directories must not be committed.
- Native binaries must be staged before .NET build or test execution.
