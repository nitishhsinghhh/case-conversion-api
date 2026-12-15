# ADR-034: Enforce Native Input and Managed Batch Limits

- Status: Accepted
- Scope: C++ conversion boundary and .NET conversion service

## Context

Native allocation is less protected than managed allocations and can amplify
oversized or repeated requests. The interop boundary needs deterministic limits
before native allocation or batch scheduling.

## Decision

- Native conversion rejects inputs larger than 5 MiB (5 * 1024 * 1024 bytes).
- Oversized input returns `ERROR_BUFFER_OVERFLOW_LIMIT_5MB`.
- The managed batch service limits the cumulative batch payload to 5 MiB.
- Managed models validate conversion choices and required request fields.
- Native functions catch exceptions and return sentinel or error strings instead
  of allowing C++ exceptions to cross the ABI.

## Consequences

- Valid callers must keep payloads within 5 MiB unless the limit is revised.
- Batch and single-request limits must be maintained consistently in code and tests.
- Sentinel strings are API compatibility details, not general exception types.
- Security and limit behavior require explicit .NET and C++ tests.
