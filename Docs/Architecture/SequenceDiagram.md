# Request Processing Sequence Diagrams

## 1. Scope

This document describes runtime sequences in the primary
`Backend/CaseConversionAPI` system:

- HTTP startup and middleware.
- JWT login.
- Single conversion.
- Batch conversion.
- Native library loading.
- Native ABI execution.
- UTF-8 marshaling and cleanup.
- Sentinel and exception paths.
- OpenTelemetry tracing.

The WordCase conversion controller is marked anonymous. Authentication is used
by the login endpoint and JWT configuration, but it is not currently required
for `/api/WordCase/convert`.

## 2. Startup Sequence

```mermaid
sequenceDiagram
    participant Host as WebApplication
    participant DI as DI Container
    participant OTEL as OpenTelemetry
    participant Auth as JWT/JwtBearer
    participant Native as ProcessStringService

    Host->>Host: Read configuration and appsettings
    Host->>OTEL: Configure resource and tracing
    OTEL->>OTEL: Register ASP.NET and HTTP instrumentation
    OTEL->>OTEL: Configure OTLP batch exporter
    Host->>Auth: Configure issuer, audience, lifetime, signing key
    Host->>DI: Register ITokenService/TokenService
    Host->>DI: Register ProcessStringService as singleton
    Host->>Host: Build middleware pipeline
    Host->>Host: Use Swagger, routing, CORS, auth, authorization
```

`ProcessStringService` loads the native library when it is first resolved.
Native startup failure can prevent or disrupt application startup/dependency
resolution, depending on host bootstrap and DI timing.

## 3. Native Library Loading Sequence

```mermaid
sequenceDiagram
    participant DI as Dependency Injection
    participant Svc as ProcessStringService
    participant Loader as NativeLibrary
    participant DLL as ProcessStringDLL

    DI->>Svc: Construct singleton
    Svc->>Svc: Select DLL/SO/DYLIB by OS
    Svc->>Svc: Build path under AppContext.BaseDirectory

    loop Up to 3 attempts
        Svc->>Loader: Load(fullPath)
        alt Library loads
            Loader-->>Svc: Native handle
        else Load failure
            Loader-->>Svc: Exception
            Svc->>Svc: Wait 50/100/200 ms
        end
    end

    alt All attempts fail
        Svc-->>DI: DllNotFoundException
    else Library loaded
        Svc->>Loader: GetExport(processStringDLL)
        Svc->>Loader: GetExport(freeString)
        Loader-->>Svc: Export addresses
        Svc->>Svc: Bind C calling-convention delegates
        Svc-->>DI: Singleton ready
    end
```

Platform library names:

| OS | Name |
| --- | --- |
| Windows | `ProcessStringDLL.dll` |
| Linux | `libProcessStringDLL.so` or `ProcessStringDLL.so` |
| macOS | `libProcessStringDLL.dylib` |

## 4. JWT Login Sequence

```mermaid
sequenceDiagram
    participant Client
    participant Auth as AuthController
    participant Token as ITokenService
    participant JWT as JwtSecurityTokenHandler

    Client->>Auth: POST /api/Auth/login
    Auth->>Auth: Parse LoginRequest
    alt Demo credentials match
        Auth->>Token: GenerateToken(username, roles)
        Token->>JWT: Create claims and HMAC-SHA256 token
        JWT-->>Token: Signed JWT
        Token-->>Auth: Token string
        Auth-->>Client: 200 with token
    else Credentials invalid
        Auth-->>Client: 401 Unauthorized
    end
```

Current login uses demo credentials and a hard-coded symmetric signing key.
It is not a production identity design.

## 5. Single Conversion Sequence

```mermaid
sequenceDiagram
    actor Client
    participant API as WordCaseController
    participant Svc as ProcessStringService
    participant OTel as ActivitySource
    participant Native as NativeLibrary
    participant ABI as processStringDLL
    participant Factory as StringConversionFactory
    participant Strategy as IStringConversion

    Client->>API: POST /api/WordCase/convert
    API->>API: Validate request object

    alt Request is null
        API-->>Client: 400 Bad Request
    else Text is null
        API-->>Client: 200 with null convertedText
    else Text is empty
        API-->>Client: 200 with empty convertedText
    else Text is populated
        API->>Svc: Convert(text, choice)
        Svc->>OTel: Start Native-C++-Process activity
        Svc->>Svc: Calculate UTF-8 byte count
        Svc->>OTel: Start native.processString activity
        Svc->>Native: Invoke processStringDLL delegate
        Native->>ABI: Cdecl call with UTF-8 pointer, len, choice, traceId

        alt Null input
            ABI-->>Native: ERROR_NULL_INPUT
        else Byte count > 5 MiB
            ABI-->>Native: ERROR_BUFFER_OVERFLOW_LIMIT_5MB
        else Choice < 0
            ABI-->>Native: ERROR_NEGATIVE_CONVERSION_CHOICE
        else Choice is invalid
            ABI-->>Native: ERROR_INVALID_CONVERSION_CHOICE
        else Valid input and choice
            ABI->>Factory: Create conversion strategy
            Factory-->>ABI: std::unique_ptr<IStringConversion>
            ABI->>Strategy: convert(std::string)
            Strategy-->>ABI: ConversionResult
            ABI->>ABI: Allocate malloc buffer
            ABI-->>Native: Native UTF-8 pointer
        end

        Native-->>Svc: IntPtr result
        alt Pointer is zero
            Svc-->>API: Empty string
        else Pointer is allocated
            Svc->>Svc: Marshal.PtrToStringUTF8
            Svc->>Native: freeString(resultPtr)
            Native->>ABI: std::free
            Svc-->>API: Managed System.String
        end

        API->>API: Detect known native sentinels
        API-->>Client: 200 ConvertResponse
    end
```

## 6. Managed/Native Memory Sequence

```mermaid
sequenceDiagram
    participant Managed as .NET
    participant Native as C++ processStringDLL
    participant Free as freeString

    Managed->>Managed: Encoding.UTF8.GetByteCount(input)
    Managed->>Managed: MarshalAs(LPUTF8Str)
    Managed->>Native: input pointer + UTF-8 byte length
    Native->>Native: Construct std::string(input, len)
    Native->>Native: Execute strategy
    Native->>Native: malloc(resultSize + 1)
    Native-->>Managed: const char* / IntPtr
    Managed->>Managed: PtrToStringUTF8 creates managed copy
    Managed->>Free: freeString(resultPtr)
    Free->>Native: std::free/malloc cleanup
```

Cleanup invariants:

- `len` is a UTF-8 byte count, not `string.Length`.
- The native pointer is freed only after marshalling.
- `freeString` runs exactly once for a non-zero pointer.
- Cleanup runs in `finally`, even if managed conversion handling throws.
- The native pointer is invalid after `freeString`.

## 7. Batch Conversion Sequence

```mermaid
sequenceDiagram
    actor Client
    participant API as WordCaseController
    participant Svc as ProcessStringService
    participant PF as Parallel.ForEachAsync
    participant N as Native Library

    Client->>API: POST /api/WordCase/convert-batch
    API->>API: Validate request and text collection

    alt Request or Texts is null
        API-->>Client: 400 Bad Request
    else Valid structure
        API->>Svc: ConvertBatchAsync(texts, choice)
        Svc->>Svc: Convert collection to list
        Svc->>Svc: Sum current payload character counts
        alt Cumulative size > 5 MiB
            Svc-->>API: ArgumentException
            API-->>Client: 400 Bad Request
        else Payload is within limit
            Svc->>Svc: Allocate ordered result array
            Svc->>PF: Range(0, count), MaxDegreeOfParallelism=4

            par Up to four native calls
                PF->>Svc: Convert(input[i], choice)
                Svc->>N: processStringDLL
                N-->>Svc: Managed result
                Svc->>Svc: results[i] = result
            and
                PF->>Svc: Convert(input[j], choice)
                Svc->>N: processStringDLL
                N-->>Svc: Managed result
                Svc->>Svc: results[j] = result
            end

            PF-->>Svc: Complete
            Svc-->>API: Ordered IEnumerable<string>
            API-->>Client: 200 with ordered array
        end
    end
```

The batch implementation reserves each output by original index. This preserves
input order even when native operations complete out of order.

The managed batch limit should be revised to aggregate UTF-8 byte counts rather
than character counts for exact consistency with the native ABI.

## 8. Native Sentinel Sequence

```mermaid
sequenceDiagram
    participant API as WordCaseController
    participant Svc as ProcessStringService
    participant ABI as Native C ABI

    API->>Svc: Convert(text, choice)
    Svc->>ABI: processStringDLL

    alt Oversized input
        ABI-->>Svc: ERROR_BUFFER_OVERFLOW_LIMIT_5MB
    else Invalid choice
        ABI-->>Svc: ERROR_INVALID_CONVERSION_CHOICE
    else Internal native exception
        ABI-->>Svc: ERROR_INTERNAL_EXCEPTION
    else Null input
        ABI-->>Svc: ERROR_NULL_INPUT
    end

    Svc->>Svc: Marshal native pointer
    Svc->>Svc: Check sentinel/return string
    Svc->>Svc: freeString
    Svc-->>API: Sentinel string

    alt 5 MiB sentinel
        API-->>Client: 200 ConvertResponse with sentinel
    else Other sentinels
        API-->>Client: 200 or future structured error response
    end
```

Sentinel strings are compatibility behavior. Future API versions should add a
structured error contract and appropriate HTTP status codes.

## 9. Exception and Native Crash Paths

```mermaid
sequenceDiagram
    participant Client
    participant API as WordCaseController
    participant Svc as ProcessStringService
    participant Native as C++ Library

    alt Managed marshalling or service exception
        Svc-->>API: Exception
        API-->>Client: 500 Internal Server Error
    else Native function catches C++ exception
        Native-->>Svc: ERROR_INTERNAL_EXCEPTION
        Svc-->>API: Sentinel string
        API-->>Client: 200 or future structured error
    else Native access violation or memory corruption
        Native-->>Native: Process fault
        Native--xClient: Backend process terminated
    end
```

No C++ exception should cross `extern "C"` exports. Native memory faults or
access violations cannot be converted into normal managed exceptions and may
terminate the whole ASP.NET process.

## 10. OpenTelemetry Sequence

```mermaid
sequenceDiagram
    participant HTTP as ASP.NET HTTP Request
    participant API as WordCaseController
    participant Svc as ProcessStringService
    participant Native as native.processString
    participant OTEL as OTLP Exporter

    HTTP->>OTEL: Start ASP.NET request span
    HTTP->>API: Routed request
    API->>Svc: Convert
    Svc->>OTEL: Start Native-C++-Process activity
    Svc->>OTEL: Start native.processString activity
    Svc->>Native: Execute
    Native-->>Svc: Result and/or sentinel
    Svc->>OTEL: Add duration, choice, byte counts, status
    Svc-->>API: Managed result
    API-->>HTTP: HTTP response
    HTTP->>OTEL: Complete ASP.NET span
    OTEL-->>OTEL: Batch and export to OTLP endpoint
```

Telemetry payloads should avoid recording raw conversion text by default.
The current implementation stores byte and character counts, choice, trace ID,
and execution duration.

## 11. Controller Error Sequence

```mermaid
sequenceDiagram
    participant Client
    participant API as WordCaseController
    participant Svc as ProcessStringService

    alt Null single-request body
        API-->>Client: 400
    else Null batch body or null texts
        API-->>Client: 400
    else Batch payload exceeds managed limit
        API-->>Client: 400
    else Unexpected managed/native service exception
        API-->>Client: 500
    else Successful native conversion
        API-->>Client: 200
    end
```

The controller currently catches unexpected exceptions locally. It does not
demonstrate an explicit global exception-middleware path in the active
`Program.cs` pipeline unless that middleware is explicitly registered.

## 12. HTTP-to-Native Summary

```text
Client
  -> ASP.NET Core middleware
  -> WordCaseController
  -> ProcessStringService
  -> NativeLibrary delegate
  -> processStringDLL
  -> ConversionChoice validation
  -> StringConversionFactory
  -> IStringConversion strategy
  -> ConversionResult
  -> malloc UTF-8 buffer
  -> PtrToStringUTF8
  -> freeString
  -> ConvertResponse
  -> JSON client response
```
