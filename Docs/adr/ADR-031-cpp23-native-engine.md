# ADR-031: Adopt C++23 for the Native Conversion Engine

- Status: Accepted
- Decision date: 2026-12-12
- Scope: `Backend/CaseConversionAPI/CppLib`

## Context

The primary native conversion engine previously used C++17 configuration and
documentation. A consistent C++23 baseline is required for source configuration,
compiler flags, build automation, static analysis, and developer documentation.

## Decision

The primary `StringConversion` native engine will require ISO C++23:

- CMake sets `CMAKE_CXX_STANDARD` to `23`.
- `CMAKE_CXX_STANDARD_REQUIRED` is enabled.
- Compiler-specific extensions are disabled.
- `cxx_std_23` is a target compile feature.
- CI uses C++23-capable cross-platform compilers.
- Windows builds use MSVC, with appropriate C++20/C++23 compatibility flags.

## Consequences

- MSVC, GCC, and Clang distributions must provide C++23 support.
- C++23-only language or library features require an explicit compiler baseline.
- The CMake configuration may fail instead of silently falling back to C++17.
- LexisCore has been migrated to C++23 in CMake; native dependency discovery
  and build staging remain component-specific work.

## Verification

- Configure CMake with C++23 explicitly.
- Build all native targets.
- Run CTest and GoogleTest suites.
- Verify format and static-analysis workflows.
