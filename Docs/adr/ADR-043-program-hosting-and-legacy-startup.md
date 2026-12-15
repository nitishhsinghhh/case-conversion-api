# ADR-043: Use Minimal Hosting and Deprecate Duplicate Startup Configuration

- Status: Accepted
- Scope: `Backend/CaseConversionAPI/DotNetAPI`

## Context

The API contains both modern minimal hosting in `Program.cs` and a legacy
`Startup` class. Duplicated configuration can cause differences in middleware,
services, Swagger, authentication, and testing.

## Decision

- Use `Program.cs` with `WebApplication` as the active host configuration.
- Treat `Startup.cs` as legacy compatibility code until it is removed or fully replaced.
- Avoid defining separate service or middleware behavior in two locations.
- Integration tests should expose the active `Program` entry point.

## Consequences

- Changes to services or middleware belong in `Program.cs`.
- `Startup.cs` should not be copied or extended without removing the duplication.
- A future cleanup can delete the legacy class once no consumers depend on it.
