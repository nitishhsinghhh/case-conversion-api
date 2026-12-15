# ADR-041: Test C++ and Managed API Behavior at Separate Boundaries

- Status: Accepted
- Scope: Native and managed test projects

## Decision

Maintain independent test layers:

- GoogleTest and CTest validate native strategies, dispatch, ABI exports, and edge cases.
- xUnit validates managed HTTP contracts, native interop, batching, and security sentinels.
- `Microsoft.AspNetCore.Mvc.Testing` provides integration-host testing for the API.
- CI runs native tests and managed integration tests on Linux, macOS, and Windows.

## Rationale

Native failures and managed contract failures have different causes and should
remain diagnosable. Native tests verify C++ behavior; managed tests verify that
marshalling, DTOs, HTTP mapping, and native deployment interact correctly.

## Verification

- Native tests must pass before managed integration tests consume the library.
- Managed tests must stage the matching OS/architecture native binary.
- Cross-platform tests must include library loading and exported-symbol resolution.
