# Native DLL and Shared-Library Interop Internals

## Scope

This document describes the native conversion bridge used by
`Backend/CaseConversionAPI`. It covers `ProcessStringDLL.dll` on Windows,
`libProcessStringDLL.so` on Linux, and `libProcessStringDLL.dylib` on macOS.

The TextOps/Lexis shared library is a separate component and is not part of
this ABI.

## Architecture

```text
ASP.NET Core
    |
    | NativeLibrary.Load
    | NativeLibrary.GetExport
    v
ProcessStringService
    |
    | C-call delegate
    v
processStringDLL(...)
    |
    v
ProcessString / StringConversionFactory
    |
    v
Allocated UTF-8 C-string
    |
    | Marshal.PtrToStringUTF8
    v
Managed System.String
    |
    | finally -> freeString
    v
Native malloc buffer released
```

The native library is loaded once as a singleton service in the ASP.NET Core
process. It is not loaded for every HTTP request.

## Exported C ABI

The public ABI is declared with `extern "C"` in
`Backend/CaseConversionAPI/CppLib/include/ProcessStringDLL.hpp`.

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

### `processStringDLL`

| Parameter | Type | Meaning |
| --- | --- | --- |
| `input` | `const char*` | Pointer to UTF-8 text bytes |
| `len` | `int` | Byte length, not character count |
| `choice` | `int` | Conversion strategy identifier |
| `traceId` | `const char*` | Optional observability identifier |
| Return | `const char*` | Allocated UTF-8 result or sentinel/error string |

Important details:

- `len` is the UTF-8 byte count calculated by .NET.
- The native implementation does not require a null terminator for input.
- Input is limited to 5 MiB:
  `5 * 1024 * 1024` bytes.
- `choice` must map to a supported `ConversionChoice`.
- `traceId` is optional and may be `nullptr`.

### `freeString`

`freeString(char* str)` releases a buffer allocated by native conversion code.
The managed service calls it in a `finally` block after marshaling the returned
pointer.

Only call `freeString` for pointers allocated by `processStringDLL`. Do not use
it for memory returned by unrelated libraries or for stack memory.

## Native Memory Model

Native allocation uses `malloc` and native cleanup uses `free`.

```cpp
char* output =
    static_cast<char*>(std::malloc(str.size() + 1));
```

The result is copied into the allocated buffer, followed by a null terminator.
Ownership is transferred to the caller after the function returns.

The managed process must follow this sequence:

1. Receive `IntPtr resultPtr`.
2. Verify that it is not `IntPtr.Zero`.
3. Convert it with `Marshal.PtrToStringUTF8`.
4. Copy/capture the managed result.
5. Call `_freeStringDelegate(resultPtr)` in `finally`.

This sequence is an explicit ownership contract:

| Operation | Owner |
| --- | --- |
| Allocate result buffer | C++ native library |
| Marshal/copy result | .NET runtime |
| Free result buffer | .NET caller through `freeString` |
| Free native library handle | `ProcessStringService.Dispose()` |

Do not return C++ `std::string` objects or pointers into temporary stack storage
through this ABI.

## Managed Function Binding

`ProcessStringService` uses `System.Runtime.InteropServices.NativeLibrary`:

- Windows: `ProcessStringDLL.dll`
- Linux: `ProcessStringDLL.so`
- macOS: `ProcessStringDLL.dylib`

The service resolves the library relative to `AppContext.BaseDirectory`, then
binds:

- `processStringDLL`
- `freeString`

The delegate signatures use the C calling convention:

```csharp
[UnmanagedFunctionPointer(CallingConvention.Cdecl)]
private delegate IntPtr ProcessStringDelegate(...);

[UnmanagedFunctionPointer(CallingConvention.Cdecl)]
private delegate void FreeStringDelegate(IntPtr ptr);
```

The UTF-8 string arguments are marshaled with `MarshalAs(UnmanagedType.LPUTF8Str)`.
Native output is marshaled with `Marshal.PtrToStringUTF8`.

## Library Loading and Retry

The native library loader:

1. Chooses the OS-specific library name.
2. Builds an absolute path under `AppContext.BaseDirectory`.
3. Calls `NativeLibrary.Load`.
4. Retries up to three times with exponential delays.
5. Throws `DllNotFoundException` after all attempts fail.

If symbol resolution fails, `NativeLibrary.GetExport` may throw for a missing
or incompatible export.

The managed service implements `IDisposable` and unloads the library handle
during disposal. Native exception failure is not a substitute for explicit
handle and buffer cleanup.

## Platform Library Names

| OS | Library name |
| --- | --- |
| Windows | `ProcessStringDLL.dll` |
| Linux | `libProcessStringDLL.so` |
| macOS | `libProcessStringDLL.dylib` |

The deployed library must be copied next to `DotNetAPI.dll` or resolved through
a location included in the process library-search path.

## Build Outputs

Build the native project before building or testing the managed API:

```powershell
cmake -S Backend/CaseConversionAPI/CppLib `
  -B Backend/CaseConversionAPI/CppLib/build `
  -DCMAKE_BUILD_TYPE=Release `
  -DCMAKE_CXX_STANDARD=23 `
  -DCMAKE_CXX_STANDARD_REQUIRED=ON `
  -DCMAKE_CXX_EXTENSIONS=OFF

cmake --build Backend/CaseConversionAPI/CppLib/build `
  --config Release --parallel 4
```

The CMake target for the shared library is `ProcessStringDLL`.

On Linux or macOS, use the equivalent CMake command with an appropriate
single- or multi-config generator.

## Input and Error Behavior

The native service rejects:

| Condition | Native result |
| --- | --- |
| `input == nullptr` | `ERROR_NULL_INPUT` |
| UTF-8 byte count > 5 MiB | `ERROR_BUFFER_OVERFLOW_LIMIT_5MB` |
| Choice < 0 | `ERROR_NEGATIVE_CONVERSION_CHOICE` |
| Choice not mapped | `ERROR_INVALID_CONVERSION_CHOICE` |

Native C++ exceptions are caught at the exported boundary. Implementation
details that escape through the C ABI are treated as host failures rather than
normal API validation results.

The .NET service recognizes
`ERROR_BUFFER_OVERFLOW_LIMIT_5MB` and exposes it as a conversion sentinel.
The REST controller currently maps this sentinel as HTTP 200. API clients should
not depend on sentinel strings as their only future error contract.

## Thread Safety

The native conversion path uses per-call request state and factory-created
strategy objects. It should not maintain shared mutable conversion state.

The managed service:

- Uses a singleton native library handle.
- Uses native function delegates concurrently.
- Applies a maximum of four native batch operations in `Parallel.ForEachAsync`.
- Preserves batch output order by writing each result to its original array index.

Native faults or crashes can still terminate the entire host process. Thread
safety does not isolate native memory faults from the managed runtime.

## Symbol Visibility

On Windows:

- `PROCESSSTRING_EXPORTS` enables `__declspec(dllexport)`.
- Other consumers use `__declspec(dllimport)` in header declarations.

On Linux and macOS:

- `API` applies default symbol visibility.
- `extern "C"` prevents C++ name mangling.
- The dynamic linker resolves the exact exported names.

Verify Windows exports with platform tools and Unix exports with:

```bash
nm -D libProcessStringDLL.so
nm -gU libProcessStringDLL.dylib
```

## Troubleshooting

### DLL or shared library not found

Confirm the native library exists next to the API assembly or in the platform
library-search path. Clean builds must stage or copy the library.

### Entry point not found

Check:

- Export name spelling.
- Architecture match (x64 vs ARM64).
- C++ ABI build settings.
- `PROCESSSTRING_EXPORTS` for Windows builds.

### Crashes or corrupted strings

Check:

- UTF-8 byte length passed in `len`.
- `nullptr` handling.
- `freeString` invocation exactly once.
- Returned pointer lifetime.
- Mismatched CRT or allocator model.

### Wrong output for Unicode

Ensure all values entering and leaving the ABI are UTF-8. Do not use
`Marshal.PtrToStringAnsi` for this API.

## Recommended Testing

Test the native library independently:

```bash
ctest --test-dir Backend/CaseConversionAPI/CppLib/build --output-on-failure
```

Managed integration tests must verify:

- Library discovery for the host OS.
- Export resolution.
- UTF-8 input and output.
- Null and empty input.
- Invalid choice values.
- 5 MiB boundary behavior.
- Batch ordering.
- Exactly-once native buffer cleanup.
