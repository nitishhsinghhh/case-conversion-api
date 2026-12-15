# Low Level Design (LLD)

## Native/Managed Interop

`WordCaseController` delegates conversion work to
`ProcessStringService`. The service dynamically loads `ProcessStringDLL`,
resolves `processStringDLL` and `freeString`, and holds native function
delegates for the application lifetime.

Managed strings are marshaled into unmanaged UTF-8 buffers for inbound calls.
The native return pointer is unmarshaled with
`Marshal.PtrToStringUTF8`; it is then released through `freeString` in a
`finally` block.

The native call signature is:

```cpp
const char* processStringDLL(
    const char* input,
    int len,
    int choice,
    const char* traceId);
```

`len` is the UTF-8 byte count. This differs from `input.Length`, which counts
managed UTF-16 characters.

## Core Class Relationships

```text
WordCaseController
        │
        ▼
ProcessService
        │
        ▼
NativeInterop
        │
        ▼
ConversionEngine
        │
        ▼
StrategyFactory
        │
        ├── UpperCaseStrategy
        ├── LowerCaseStrategy
        ├── TitleCaseStrategy
        └── SpellCheckStrategy
```

## Design Patterns

### Strategy Pattern

Encapsulates individual conversion algorithms behind a common interface.

```text
IConversionStrategy
        ▲
        │
   Concrete Strategies
```

### Factory Pattern

Responsible for selecting and creating the appropriate strategy implementation.

### Proxy Pattern

The .NET service acts as a managed proxy over the native C++ library.

## Layer Responsibilities

| Layer      | Responsibility           |
| ---------- | ------------------------ |
| Controller | HTTP handling            |
| Service    | Business orchestration   |
| Interop    | Native invocation        |
| Engine     | Processing execution     |
| Strategy   | Algorithm implementation |
