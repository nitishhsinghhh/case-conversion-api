# ADR-039: Expose Single and Batch Conversion Operations through REST

- Status: Accepted
- Scope: `Backend/CaseConversionAPI/DotNetAPI`

## Decision

Expose:

- `POST /api/WordCase/convert` for a single conversion.
- `POST /api/WordCase/convert-batch` for ordered concurrent conversions.

The REST controller is the HTTP boundary and the managed service is the interop
boundary. Native processing remains synchronous inside `ProcessStringService`,
while batch orchestration is asynchronous to the caller.

## Consequences

- Batch results preserve input order.
- Batch payload size is validated before native processing.
- HTTP status mapping must distinguish validation errors, native sentinels, and host failures.
- The native single-conversion sentinel currently being returned as HTTP 200
  should be reviewed for a more explicit error contract in future API versions.
