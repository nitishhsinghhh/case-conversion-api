# ADR-042: Keep TextOps/Lexis as a Separately Governed Component

- Status: Accepted
- Scope: `Backend/TextOps.Service`

## Context

`TextOps.Service` is a separate spell-check and native interop component. It has
different dependencies, runtime, CMake configuration, and platform assumptions
from the primary Case Conversion API.

## Decision

- Keep TextOps/Lexis as an independent component in source and documentation.
- Use C++23/.NET 11 consistently across the repository baseline.
- Keep ICU/nuspell native dependency setup component-specific.
- Migrate build and native staging paths explicitly rather than coupling it to
  the Case Conversion shared-library layout.

## Consequences

- Repository-wide C++23/.NET 11 statements describe the primary platform, not every component.
- Lexis builds require ICU and nuspell on the target platform.
- Native library discovery, dictionary paths, and macOS Homebrew assumptions require
  separate deployment and CI work.
