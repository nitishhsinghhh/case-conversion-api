# ADR-038: Use Singleton Managed Ownership for the Native Library

- Status: Accepted
- Scope: `Backend/CaseConversionAPI/DotNetAPI`

## Decision

Register `ProcessStringService` as a singleton in ASP.NET Core dependency
injection. This service owns native handles, resolved function delegates, and
the library lifetime for the application process.

For the TextOps component, register `IManagedSpellCheckService` as a singleton
for the same native-handle ownership reason.

## Rationale

- Native library loading is expensive and should not occur for every request.
- Exported delegates can be reused after successful resolution.
- A single native engine owner makes finalization and handle disposal explicit.
- Singleton lifetime is compatible with the stateless conversion request model.

## Consequences

- Native library startup failures occur during first application resolution and
  should be visible in startup or health diagnostics.
- The service must remain thread-safe and must not share mutable request state.
- Batch operations may call `Convert` concurrently while using the shared native handle.
