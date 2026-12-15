# ADR-032: Adopt .NET 11 for the Managed Conversion API

- Status: Accepted
- Decision date: 2026-12-12
- Scope: `Backend/CaseConversionAPI/DotNetAPI` and
  `Backend/CaseConversionAPI/Tests/DotNetTests`

## Context

The main managed API and its integration tests use the .NET runtime while
interacting with native C++ libraries. The managed and native toolchain baselines
must be declared consistently across project files, CI, containers, and setup
documentation.

## Decision

- The main API targets `net11.0`.
- The main test project targets `net11.0`.
- CI installs the `11.0.x` SDK.
- Docker build and runtime stages use .NET 11 images.
- Native interop must remain independent of the .NET framework version.

## Consequences

- Deployments must run on a .NET 11-capable SDK or runtime.
- Package versions must support net11.0 and be checked for vulnerabilities.
- The separate `TextOps.Api` project remains outside this migration scope until
  it is reviewed; it currently targets .NET 8.
- Production release automation must not install an older .NET SDK.

## Verification

- `dotnet restore`
- `dotnet build`
- `dotnet test`
- Publish and start the API with the native library staged in the output directory.
