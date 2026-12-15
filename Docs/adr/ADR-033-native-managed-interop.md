# ADR-033: Preserve the C ABI and Dynamic Native Library Boundary

- Status: Accepted
- Scope: Native conversion engine and ASP.NET Core API

## Context

The managed API must call native C++ code across process boundaries without
depending on C++ name mangling or compile-specific object layouts.

## Decision

- Export native functions with `extern "C"` and stable C ABI signatures.
- Keep `processStringDLL(...)` and `freeString(char*)` as the primary exports.
- Load platform-specific libraries dynamically using
  `System.Runtime.InteropServices.NativeLibrary`.
- Resolve Windows, Linux, and macOS library names and symbols at runtime.
- Pass UTF-8 bytes across the managed/native boundary.
- Copy returned native UTF-8 memory into a managed string, then call `freeString`.

## Exported Contract

```cpp
extern "C" {
const char* processStringDLL(
    const char* input,
    int len,
    int choice,
    const char* traceId);

void freeString(char* str);
}
```

## Consequences

- Native crashes can terminate the managed process because execution remains in-process.
- Native memory ownership is explicit and must be preserved in all success and error paths.
- ABI signature changes require managed marshalling updates and cross-platform tests.
