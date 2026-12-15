# Native-to-Managed Memory Ownership Model

## Objective

Prevent memory leaks, allocator mismatch, and double-free conditions across the .NET and C++ boundary.

## Ownership Flow

```text
.NET Runtime
     │
     │ P/Invoke
     ▼
C++ Engine
     │
     │ Allocates char*
     ▼
Returned Buffer
     │
     ▼
.NET Marshals String
     │
     │ Calls freeString()
     ▼
C++ Releases Buffer
```

## Ownership Rules

### Native Runtime

Responsible for:

* Buffer allocation
* Internal object lifetime
* RAII cleanup

### Managed Runtime

Responsible for:

* Marshaling results
* Invoking cleanup APIs
* Releasing unmanaged resources

## Safety Guarantees

* Deterministic ownership transfer
* No allocator mismatch
* No shared mutable state
* Predictable cleanup under failure conditions

## Marshaling

### Inbound marshaling

Before calling `processStringDLL`, the managed service:

1. Calculates the UTF-8 byte count with `Encoding.UTF8.GetByteCount(input)`.
2. Converts the managed string to an unmanaged UTF-8 representation using
   `MarshalAs(UnmanagedType.LPUTF8Str)`.
3. Passes the byte count through `len`, rather than `input.Length`.
4. Passes the conversion choice and optional trace ID.

Passing byte length prevents truncation or buffer mismatches for multi-byte
Unicode input.

### Outbound unmarshalling

The native function returns an `IntPtr`, not a managed string. The managed
service unmarshals it with `Marshal.PtrToStringUTF8(resultPtr)`.

No native buffer should be considered valid after `freeString` is called.
The managed string is an independent copy and may be used normally after cleanup.

### Cleanup sequence

```text
Managed call
    -> Native allocate
    -> Native return IntPtr
    -> Marshal.PtrToStringUTF8
    -> finally: freeString(IntPtr)
    -> return managed string
```

## Exported ABI

```cpp
extern "C"
{
    const char* processStringDLL(
        const char* input,
        int len,
        int choice,
        const char* traceId);

    void freeString(char* str);
}
```

This contract defines the ownership boundary between managed and unmanaged execution environments.
