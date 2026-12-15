# Case Conversion API — Detailed Design Document

## Document Status

| Item | Value |
| --- | --- |
| Primary component | `Backend/CaseConversionAPI` |
| Native baseline | C++23 |
| Managed baseline | .NET 11 / ASP.NET Core |
| Native transport | C ABI through dynamically loaded shared library |
| External transport | REST/JSON |
| UI | React + TypeScript + Vite |
| Last implementation alignment | 2026-12-14 |

The TextOps/Lexis component is separate but has also been migrated to the
repository baseline of C++23 and .NET 11.

## 1. Purpose

The Case Conversion API demonstrates a polyglot design:

- C++ implements string conversion algorithms and native memory ownership.
- .NET 11 exposes REST endpoints and orchestrates native execution.
- Native output crosses a C-compatible ABI instead of exposing C++ classes.
- React provides a browser interface for single and batch conversions.
- Docker and GitHub Actions provide cross-platform build and deployment paths.

## 2. Goals

- Execute case transformations in a native C++ engine.
- Preserve a stable C ABI for cross-platform interop.
- Return deterministic and ordered batch results.
- Limit native allocation and managed batch payload sizes.
- Correlate HTTP and native spans with OpenTelemetry.
- Support Windows DLL, Linux SO, and macOS DYLIB builds.
- Keep conversion algorithms isolated behind strategies.
- Provide native and managed test suites.

## 3. Non-Goals

- Persistent conversion history or user storage.
- Distributed native execution.
- Native object exposure across the process boundary.
- Guaranteed native fault isolation from the managed process.
- A production-ready identity system in the current demo implementation.
- gRPC activation in the active API host.

## 4. System Context

```text
Browser / TypeScript client
            |
            | HTTP/JSON
            v
NGINX / ASP.NET Core
            |
            | ProcessStringService
            v
NativeLibrary / C ABI
            |
            v
ProcessStringDLL
            |
            v
C++ Strategy / Factory
```

The primary implementation is an in-process host. Native code executes inside
the ASP.NET Core process; there is no sidecar or network RPC hop.

## 5. Component Responsibilities

### 5.1 React Frontend

The frontend:

- Collects conversion input.
- Sends requests to the REST API.
- Displays success and error responses.
- Uses TypeScript request and response models.

### 5.2 ASP.NET Core API

The API:

- Parses and validates HTTP DTOs.
- Maps controller exceptions and validation failures to HTTP responses.
- Owns application authentication and CORS configuration.
- Executes native conversion calls.
- Generates OpenTelemetry traces.
- Serves Swagger/OpenAPI documentation.

### 5.3 Managed Interop Service

`ProcessStringService`:

- Dynamically loads the OS-specific native library.
- Resolves `processStringDLL` and `freeString`.
- Holds native library and delegate lifetime state.
- Marshals UTF-8 request data.
- Copies native result pointers into managed strings.
- Frees native result buffers.
- Implements batch-size validation and ordered parallel execution.

It is registered as a singleton in the active minimal host.

### 5.4 C++ Engine

The native engine:

- Maps integer choices to conversion types.
- Creates a strategy through `StringConversionFactory`.
- Executes conversion logic.
- Allocates the returned C-string.
- Applies the 5 MiB input limit.
- Catches implementation failures at the ABI boundary.

## 6. Native Architecture

### 6.1 Strategy Pattern

`IStringConversion` declares the conversion contract:

```cpp
virtual ConversionResult convert(const std::string& input) const = 0;
```

Concrete strategies include:

- Alternating case
- Capitalize words
- Lower case
- Upper case
- Sentence case
- Toggle case
- Reverse
- Remove vowels
- Remove spaces
- Invert words
- Snake case
- Kebab case
- LeetSpeak

`StringConversionFactory` maps `ConversionType` to a
`std::unique_ptr<IStringConversion>`. `Client` or `ProcessString` acts as the
dispatcher/context for strategy execution.

Adding a conversion requires:

1. A concrete strategy implementation.
2. A `ConversionType` entry.
3. A factory mapping.
4. A native ABI-choice mapping.
5. C++ tests.
6. .NET contract tests.
7. API and UI documentation updates.

### 6.2 C ABI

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

`extern "C"` prevents C++ name mangling and keeps the boundary language-neutral.
No C++ object, virtual table, STL container, exception, or reference crosses
the export boundary.

## 7. Managed Interop Design

### 7.1 Library Discovery

`ProcessStringService` chooses the library name according to the running OS:

| OS | Library |
| --- | --- |
| Windows | `ProcessStringDLL.dll` |
| Linux | `ProcessStringDLL.so` |
| macOS | `ProcessStringDLL.dylib` |

The service loads the library with `NativeLibrary.Load` and resolves exports
with `NativeLibrary.GetExport`.

This is an explicit runtime-loader design rather than static `[DllImport]`.

### 7.2 Function Delegates

```csharp
[UnmanagedFunctionPointer(CallingConvention.Cdecl)]
private delegate IntPtr ProcessStringDelegate(
    [MarshalAs(UnmanagedType.LPUTF8Str)] string input,
    int len,
    int choice,
    [MarshalAs(UnmanagedType.LPUTF8Str)] string traceId);

[UnmanagedFunctionPointer(CallingConvention.Cdecl)]
private delegate void FreeStringDelegate(IntPtr ptr);
```

The managed service uses the C calling convention.

### 7.3 Inbound Marshalling

Managed string lengths are UTF-16 character counts. Native `len` is the UTF-8
byte count. The managed service calculates:

```csharp
int byteCount = Encoding.UTF8.GetByteCount(input);
```

It passes the UTF-8 bytes into the C ABI and passes `byteCount` in `len`.

This is required for multi-byte characters because `string.Length` is not a
byte length.

### 7.4 Outbound Unmarshalling

`processStringDLL` returns `IntPtr`. The managed service does not interpret it
as a managed string:

```csharp
string result =
    Marshal.PtrToStringUTF8(resultPtr) ?? string.Empty;
```

`PtrToStringUTF8` creates a managed copy. The native buffer is independent and
must be released after the copy completes.

### 7.5 Cleanup Sequence

```text
Managed call
  -> Native malloc allocation
  -> Native return IntPtr
  -> Marshal.PtrToStringUTF8
  -> freeString in finally
  -> Return managed string
```

The native buffer is freed exactly once. Native memory is not tracked by the
.NET garbage collector.

## 8. Memory Ownership

### 8.1 Allocation Contract

- C++ allocates returned result buffers with `malloc`.
- C++ owns each allocated native result until ownership is transferred.
- .NET copies the result with UTF-8 marshalling.
- .NET invokes `freeString` after copying.
- The native library handle is released by `ProcessStringService.Dispose`.

### 8.2 Safety Invariants

- A non-null native result must be copied before cleanup.
- `freeString` must execute exactly once for each returned non-null pointer.
- Cleanup must execute through `finally`, including managed marshalling errors.
- Native pointers must not be stored after cleanup.
- Native and managed allocators must not be mixed.

Native faults remain process faults. Interop safety does not isolate a native
access violation or corruption from the ASP.NET Core process.

## 9. HTTP API

### 9.1 Single Conversion

```http
POST /api/WordCase/convert
Content-Type: application/json
```

```json
{
  "text": "hello world",
  "choice": 11
}
```

Success response:

```json
{
  "input": "hello world",
  "choiceId": 11,
  "convertedText": "hello_world"
}
```

Actual JSON names come from `ConvertRequest` and `ConvertResponse`
serialization properties.

### 9.2 Batch Conversion

```http
POST /api/WordCase/convert-batch
Content-Type: application/json
```

```json
{
  "texts": ["hello", "world"],
  "choice": 3
}
```

The batch endpoint:

- Validates that the request and text collection are non-null.
- Converts the collection to a list.
- Rejects cumulative payloads above 5 MiB.
- Uses `Parallel.ForEachAsync`.
- Limits native parallelism to four operations.
- Writes results at their original array indexes.
- Preserves input order.

The native batch limit uses characters in the current managed implementation
for size calculation; future documentation and code should switch to explicit
UTF-8 byte counts for consistency with the native ABI.

### 9.3 Authentication

The API has a login endpoint:

```http
POST /api/Auth/login
```

The current implementation contains demo credentials and a hard-coded
symmetric signing key. These values are not production-safe.

JWT configuration:

- Issuer and audience are read from configuration with fallback values.
- HMAC-SHA256 signs tokens.
- Tokens expire after two hours.
- Clock skew is set to zero.
- The WordCase controller is marked anonymous.

Before production use, credential and key storage must be externalized.

## 10. Native Input and Choice Validation

The C ABI rejects:

| Condition | Sentinel |
| --- | --- |
| Null input | `ERROR_NULL_INPUT` |
| Input over 5 MiB | `ERROR_BUFFER_OVERFLOW_LIMIT_5MB` |
| Negative choice | `ERROR_NEGATIVE_CONVERSION_CHOICE` |
| Invalid choice | `ERROR_INVALID_CONVERSION_CHOICE` |

Supported choices are 1 through 13 in `ConversionChoice`.

The managed service currently:

- Returns empty output for empty or null conversion text.
- Recognizes the 5 MiB sentinel.
- Returns HTTP 200 for the current 5 MiB sentinel response.
- Returns HTTP 400 for managed batch payload violations.
- Returns HTTP 500 for unexpected exceptions.

Future API versions should use structured error DTOs and HTTP 413 or another
documented validation status instead of sentinel-only success responses.

## 11. Error Handling

### 11.1 Native Boundary

The C++ exported boundary catches exceptions and converts recoverable failures
to sentinel strings. C++ exceptions must not escape `extern "C"` exports.

### 11.2 Managed Boundary

`WordCaseController`:

- Returns HTTP 400 for a null or invalid structural batch payload.
- Maps `ArgumentException` from the batch service to HTTP 400.
- Maps unexpected exceptions to HTTP 500.
- Bypasses auth middleware for integration tests in the `Testing` environment.

There is also a `GlobalExceptionMiddleware` implementation in source, but the
active `Program.cs` file does not explicitly add it to the middleware pipeline.

## 12. Threading and Concurrency

The native conversion path keeps request state local and factory-created strategy
objects local to each call.

The singleton `ProcessStringService` may be called concurrently. Native function
delegates and the native library handle are reusable. Mutable request state must
not be stored in shared native conversion objects.

The batch implementation writes to a preallocated result array with the original
input index. This preserves result order while independent tasks execute.

Batch concurrency is limited to four native calls. On non-M2 hardware this is
still a configurable design limit in the current implementation, not a hardware
guarantee.

## 13. Observability

The managed host configures OpenTelemetry tracing with:

- `CaseConversion.Engine` activity source.
- ASP.NET Core instrumentation.
- HTTP client instrumentation.
- OTLP batch export.
- `OTEL_EXPORTER_OTLP_ENDPOINT` configuration.

Native calls add information such as:

- Native method name.
- UTF-8 byte count.
- Conversion choice.
- Trace ID.
- Execution duration.
- Success or error status.

Telemetry must not record raw sensitive input as a default span attribute.

## 14. Build and Deployment

### 14.1 Native Build

The C++ engine uses CMake:

```bash
cmake -S Backend/CaseConversionAPI/CppLib \
  -B Backend/CaseConversionAPI/CppLib/build \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_CXX_STANDARD=23 \
  -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DCMAKE_CXX_EXTENSIONS=OFF

cmake --build Backend/CaseConversionAPI/CppLib/build \
  --config Release --parallel 4
```

The CMake project produces:

- `StringConversionLib`
- `ProcessStringDLL`
- `app`
- `runTests`

### 14.2 Managed Build

```bash
dotnet restore
dotnet build --configuration Release
dotnet test
dotnet publish --configuration Release --framework net11.0
```

Clean managed builds require the native binary to be present or copied as part
of native build orchestration.

### 14.3 Docker

The Docker build:

1. Installs C++ build tools.
2. Builds the C++ shared library.
3. Publishes the .NET 11 API.
4. Copies the matching native library into the publish output.
5. Starts `DotNetAPI.dll` in the ASP.NET runtime image.

The image must match:

- Host OS.
- CPU architecture.
- Native library ABI.
- Managed runtime.

### 14.4 CI

GitHub Actions validates C++23 compilation, native tests, quality checks,
managed tests, Docker distribution, security, and telemetry flows.

CI must stage the correct native artifact before .NET build/test execution.

## 15. Testing Strategy

### 15.1 C++ Tests

GoogleTest validates:

- Individual conversion strategies.
- Strategy factory selection.
- Client dispatch.
- Native process flow.
- Invalid choices.
- Empty and special-character inputs.
- Large payload behavior.

CTest discovers the generated test suite.

### 15.2 .NET Tests

xUnit validates:

- Single conversion behavior.
- Batch behavior.
- Out-of-range choices.
- Large payload sentinels.
- Native interop cleanup.
- HTTP integration behavior.

`Microsoft.AspNetCore.Mvc.Testing` allows the API to run inside integration tests.

### 15.3 Cross-Layer Tests

Cross-layer tests must verify:

- Native library discovery.
- Export resolution.
- x64/ARM64 architecture compatibility.
- UTF-8 input and output.
- 5 MiB boundaries.
- Exactly-once native cleanup.
- Ordered batch results.
- DLL/SO/DYLIB loading on each OS.

## 16. Security

### 16.1 Payload Protection

- Maximum native input: 5 MiB.
- Maximum managed cumulative batch: 5 MiB.
- Invalid choices are rejected at the native boundary.
- No native C++ exceptions should cross `extern "C"`.

### 16.2 ABI Protection

- Use exact exported names.
- Validate native pointers before unmarshalling.
- Copy native output before cleanup.
- Never pass managed pointers into native code unless explicitly pinned.
- Pinning is not required for the current string delegates.

### 16.3 Container Protection

- Use minimal runtime dependencies.
- Run containers according to deployment policy.
- Verify native library permissions.
- Limit network exposure through NGINX or ingress policy.
- Avoid shipping secrets in images or source.

### 16.4 Authentication Risk

The current demo login and hard-coded JWT signing key must be replaced before
production deployment. The JWT implementation is a demonstration of middleware,
not a complete identity or credential-management system.

## 17. Extensibility

### 17.1 Add a Conversion

1. Add the strategy implementation.
2. Extend `ConversionType`.
3. Register it in `StringConversionFactory`.
4. Map its integer choice in `ConversionChoice`.
5. Add C++ tests.
6. Add managed contract tests.
7. Update the frontend choice mapping.

### 17.2 Add a New Transport

A future gRPC or messaging transport should reuse `ProcessStringService` rather
than calling native exports directly. It must apply the same UTF-8,
payload-limit, cleanup, and trace semantics.

gRPC is not active until its service implementation and host registration exist.

## 18. Tradeoffs

### Benefits

- Native performance for string transformations.
- Stable C ABI.
- Strong separation of native strategies.
- Cross-platform builds.
- Managed observability and HTTP infrastructure.

### Costs

- Native and managed build orchestration are coupled.
- Native crashes can terminate the host process.
- Shared-library discovery is platform-dependent.
- UTF-8 and ownership contracts require precise implementation.
- Batch and native limits must remain synchronized.
- Legacy `Startup.cs` and active minimal hosting can drift if not maintained.

## 19. Known Implementation Gaps

The design document should not treat these as already-complete features:

- `TextOps/Lexis` migration validation still depends on platform-specific
  ICU/nuspell native dependencies.
- Native binary staging is not automatically guaranteed by every clean build.
- Some custom middleware source files are present but not wired by `Program.cs`.
- The 5 MiB sentinel is currently returned as HTTP 200 in the conversion endpoint.
- The batch service uses character counts for aggregate size in some managed code
  while the native ABI uses UTF-8 byte counts.
- JWT login uses demo credentials and a hard-coded signing key.
- gRPC package/proto references do not prove that a gRPC endpoint is active.
- Historical performance claims require revalidation against the C++23/.NET 11 build.

## 20. Architectural References

- [HLD](../Architecture/HLD.md)
- [LLD](../Architecture/LLD.md)
- [Memory ownership](../Architecture/MemoryOwnership.md)
- [DLL internals](../DLL_INTERNALS/README.md)
- [ADR index](../adr/DECISION_LOG.md)
- [Deployment guide](../deployment/deployment.md)
