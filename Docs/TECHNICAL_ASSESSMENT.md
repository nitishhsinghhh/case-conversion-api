# Technical Assessment

## 1. Executive Summary

This repository is a polyglot systems project built around an in-process native/managed boundary:

```text
React/TypeScript
  -> ASP.NET Core REST API
  -> NativeLibrary dynamic loading
  -> C ABI
  -> C++23 conversion engine
  -> Native malloc/free result lifecycle
```

The primary `Backend/CaseConversionAPI` component has been substantially
modernized toward C++23 and .NET 11. It has cross-platform CMake targets,
native and managed test suites, OTLP instrumentation, Docker packaging, and
GitHub Actions validation.

The project should be considered a technically credible systems prototype, not
yet a production-hardened platform. The highest-risk gaps are:

1. Clean managed builds can proceed without native binaries, but CI and
   integration tests must explicitly build and stage the matching library.
2. TextOps/Lexis native dependencies remain platform-specific.
3. Historical or newly added native binaries still need architecture and ABI validation.
4. JWT uses a demo credential and hard-coded signing key.
5. Native crashes can terminate the whole managed process.
6. The API returns native error sentinels as HTTP success for one security case.
7. Several historical performance claims have not been revalidated against the
   current C++23/.NET 11 artifacts.

## 2. System Boundary

### 2.1 Primary Components

| Component             | Responsibility                                                  | Current Baseline  |
| --------------------- | --------------------------------------------------------------- | ------------------|
| C++ conversion engine | Algorithms, strategy/factory dispatch, native buffer allocation | C++23             |
| C ABI shared library  | Stable exported functions for language-neutral interop          | C-compatible      |
| .NET API              | HTTP validation, authentication, orchestration, telemetry       | net11.0           |
| xUnit suite           | Managed API and native integration tests                        | net11.0           |
| React/Vite UI         | Browser request and response presentation                       | TypeScript        |
| Docker                | Native build, managed publish, runtime packaging                | Multi-stage       |
| NGINX                 | Reverse proxy and least-connections balancing                   | Optional topology |
| TextOps/Lexis         | Spell-check native and managed services                         | C++23/.NET 11     |

### 2.2 Trust Boundaries

The system has four important trust boundaries:

1. **Browser to ASP.NET**
   - HTTP parsing, JSON model binding, API policy, CORS, and authentication.
2. **Managed to native**
   - UTF-8 marshaling, integer values, native pointers, library loading, and cleanup.
3. **Native library to operating system**
   - Dynamic linking, allocator behavior, virtual memory, architecture, and runtime dependencies.
4. **Container to infrastructure**
   - Ports, image architecture, environment variables, secrets, and network policy.

Each boundary should be tested independently and with fault injection.

## 3. Architectural Strengths

### 3.1 Clear Native/Managed Separation

The C++ engine is isolated from ASP.NET DTOs and HTTP concerns. The managed
service owns native lifecycle and the REST controller owns HTTP semantics.

This separation permits:

- Native implementation changes without HTTP contract changes.
- Independent C++ and managed test suites.
- Cross-platform library loading.
- Strategy extensibility.

### 3.2 Explicit Ownership Contract

Native results are allocated by C++ and released by managed code through
`freeString`. This is preferable to ambiguous ownership or automatic marshaller
freeing of unmanaged memory.

The intended invariant is:

```text
Exactly one freeString call
  for each non-null processStringDLL result
  after PtrToStringUTF8
  and before the native pointer leaves scope.
```

### 3.3 Stable C ABI

`extern "C"` avoids C++ name mangling and STL object exposure. The exports are
primitive C-compatible pointers and integers.

ABI stability is a stronger design than exposing C++ classes directly because
it reduces dependency on compiler ABI and container layout.

### 3.4 Strategy and Factory Extensibility

The native engine uses `IStringConversion`,
`StringConversionFactory`, and concrete conversion strategies.

This is appropriate for conversion selection:

- Algorithms are isolated.
- Dispatch is centralized.
- Strategies can be unit-tested independently.
- C ABI choice validation remains at the system boundary.

### 3.5 Cross-Platform Automation

GitHub Actions includes native Linux, macOS, and Windows builds and quality
validation. CMake targets C++23 explicitly, and managed workflows install the
.NET 11 SDK.

## 4. Staff-Level Architecture Risks

### 4.1 Native Fault Containment

Severity: Critical

The library executes inside the ASP.NET process. An access violation,
stack corruption, heap corruption, or ABI mismatch can terminate every replica
process on that host.

Mitigation options:

- Preserve current in-process design only for acceptable, well-hardened workloads.
- Add native address-sanitizer, undefined-behavior-sanitizer, and symbol-backed
  crash tests to CI.
- Add process-level health and readiness checks.
- For stronger isolation, move native execution into an out-of-process worker
  and communicate through gRPC, named pipes, Unix sockets, or a message queue.
- Use multiple replicas so native crashes do not remove all capacity.

In-process P/Invoke should be an explicit tradeoff, not presented as a fault-isolated
architecture.

### 4.2 Native/Managed Build Coupling

Severity: High

The managed project references native binary paths. A clean checkout may not
contain the binary, while managed restore/build assumes it exists.

Required invariant:

```text
No .NET build or test may begin until its matching native artifact exists.
```

Recommended implementation:

1. Create an MSBuild target or build orchestration script that locates or builds
   the native library.
2. Define an explicit native output directory.
3. Copy matching OS/architecture artifacts to `AppContext.BaseDirectory`.
4. Fail clearly if architecture or platform mismatches occur.
5. Make CI assert the native exports after build.

### 4.3 ABI and Signature Evolution

Severity: High

The ABI is a product contract. Changing:

- argument order,
- `len` semantics,
- integer widths,
- string encoding,
- return pointer meaning,
- cleanup function names,
- calling convention,

can silently corrupt memory or crash the process.

Mitigations:

- Add an ABI compatibility test executable.
- Verify exported symbol names on every platform.
- Add a native ABI version export.
- Define a signed or versioned native package.
- Keep old exports alive during managed upgrade transitions.
- Reject mismatched native/managed versions at startup.

### 4.4 UTF-8 and Payload Semantics

Severity: High

The managed-to-native length is a byte count, while many managed APIs operate
on UTF-16 character counts. The implementation is correct only if:

- `len = Encoding.UTF8.GetByteCount(input)`.
- native input is constructed using `len`.
- output is unmarshaled with UTF-8.
- native limits are compared in bytes.

The managed batch implementation currently uses a character count in one
aggregate-size calculation. It should use UTF-8 bytes to match the native
boundary exactly.

### 4.5 Sentinel-Based Errors

Severity: High

Native error strings share the result channel with successful text. This makes
it easy for conversion output to be confused with an error.

Recommended evolution:

```text
const char* result
int nativeStatus
char* result
char* error
```

Or, use a C-compatible status/result struct.

The HTTP API should return structured errors and status codes such as:

- 400 for invalid choice.
- 413 for payload-too-large.
- 500 for internal native or managed failure.

The current 5 MiB sentinel being returned with HTTP 200 is not a production
error contract.

### 4.6 Security Configuration

Severity: Critical

The current JWT implementation contains:

- Demo credentials.
- A hard-coded HMAC signing key.
- Conversion endpoint marked anonymous.

These are acceptable for a local learning or integration environment only.
Production requires:

- Key from an environment secret or key vault.
- Key rotation.
- An identity provider or database-backed credential system.
- Controlled authorization policies.
- Short-lived access and optional refresh flow.
- Swagger exposure controls.
- CORS restrictions for deployed origins.

### 4.7 Package Vulnerability

Severity: High

Local restore validation reported NU1903 for
`Microsoft.Bcl.Cryptography 10.0.2`, described as a known high-severity
vulnerability.

The project should:

- Run `dotnet list package --vulnerable --include-transitive`.
- Upgrade the direct/transitive package chain.
- Record NuGet audit exceptions explicitly.
- Fail CI on newly introduced severity thresholds.

### 4.8 Separate TextOps Migration

Severity: Medium

`TextOps.Service` is migrated to C++23/.NET 11 with:

- ICU 78.3.
- nuspell.
- macOS Homebrew assumptions.
- Hard-coded dictionary/library paths.
- A separate native service lifetime.

Repository-wide statements that the entire platform is C++23/.NET 11 are
incorrect unless explicitly limited to `Backend/CaseConversionAPI`.

## 5. Scalability Model

### 5.1 In-Process Cost

For a single conversion, request cost consists of:

```text
HTTP parsing
  + DTO validation
  + UTF-16 to UTF-8 conversion/marshal
  + native allocation
  + O(n) strategy execution
  + native result allocation
  + UTF-8 to managed copy
  + native free
  + JSON serialization
```

This avoids a network hop but repeats marshalling and native heap operations.

### 5.2 Batch Cost

The batch implementation:

- Converts an enumerable to a list.
- Uses character sums for cumulative size in the current code.
- Uses `Parallel.ForEachAsync`.
- Limits native parallelism to four.
- Writes preallocated results by index.

Batching is useful for throughput but creates multiple native heap allocations.
The limit and concurrency should be configurable from service options rather
than constants.

### 5.3 Replication

Horizontal replication is appropriate because conversion state is stateless.
Each replica must:

- Load the same native library ABI.
- Use the same native and managed limits.
- Configure the same JWT issuer/audience/key source.
- Export equivalent telemetry metadata.
- Be eligible for independent native crash recovery.

### 5.4 Capacity Targets

No existing performance claim should be treated as a release target until
reproduced on the current baseline.

Recommended acceptance metrics:

| Metric           | Target Definition                             |
| ---------------- | --------------------------------------------- |
| P50/P95/P99      | Repeated benchmark by payload and concurrency |
| Native execution | Instrumented per exported call                |
| Marshal cost     | Separate managed/native timing                |
| Heap stability   | RSS and native heap delta over repeated runs  |
| GC impact        | Heap size and pause metrics                   |
| Error rate       | HTTP and native sentinel rates                |
| Crash rate       | Native crash count per million calls          |
| Batch ordering   | 100% index preservation                       |

## 6. Release and CI Model

### 6.1 Current Coverage

The repository includes workflows for:

- Cross-platform native builds.
- C++ formatting and static analysis.
- GoogleTest/CTest.
- .NET restore/build/test.
- Native/managed integration tests.
- Docker distribution.
- Production release.
- Telemetry verification.
- Security analysis.

### 6.2 Release Baseline

The primary projects, release workflow, Docker configuration, and TextOps
project use .NET 11. Release automation must continue to verify the SDK,
target framework, native architecture, and native exports before publishing.

Recommended release gate:

```text
Tag valid
  -> verify target framework net11.0
  -> verify SDK 11.0.x
  -> build C++23 matching architecture
  -> verify exports
  -> run native tests
  -> stage native artifact
  -> run managed tests
  -> publish artifact
  -> scan dependencies
  -> build and scan container
  -> create immutable release
```

### 6.3 Artifact Contracts

A release artifact should include:

- Managed assembly and dependencies.
- Matching native library.
- CMake build provenance.
- Compiler and standard metadata.
- OS/architecture metadata.
- Package SBOM.
- Native symbol verification.
- Test summaries.
- Container digest.

## 7. Security Threat Model

### 7.1 Request Abuse

Threat:

- Oversized text.
- Excessive batch count.
- Invalid conversion choices.
- High concurrency.
- Slow or malicious clients.

Controls:

- 5 MiB native limit.
- 5 MiB aggregate batch limit.
- HTTP body limit.
- NGINX and ingress limits.
- Choice allowlist.
- Timeouts and concurrency limits.
- Container resource limits.

### 7.2 Native Memory Attack

Threat:

- Buffer mismatch.
- Integer overflow in `len`.
- Null pointer.
- Double-free.
- Use-after-free.
- Output allocator mismatch.

Controls:

- Validate `len` before native size conversion.
- Reject negative length.
- Reject null input.
- Use `malloc/free` consistently.
- Verify output pointer before marshalling.
- Free once in `finally`.
- Run ASan/UBSan tests.

### 7.3 Supply Chain

Controls:

- Dependabot or equivalent updates.
- NuGet audit.
- CodeQL.
- Container image scanning.
- Pinned GitHub Actions where governance requires it.
- SBOM for release images.
- Digest pinning for runtime images.

### 7.4 Credential and Secret Exposure

Controls:

- Remove hard-coded JWT key.
- Externalize OpenTelemetry and infrastructure endpoints.
- Avoid logging payload text or trace secrets.
- Restrict Swagger in production.
- Add secret scanning to CI.

## 8. Observability

The project instruments:

- ASP.NET Core requests.
- HTTP client calls.
- Native library loading.
- Native conversion duration.
- Conversion choice.
- UTF-8 byte count.
- Trace ID.
- Native sentinel states.

Recommended additions:

- Structured correlation ID middleware.
- Explicit native health metric.
- Native crash count.
- Native call rejection count.
- Batch size histogram.
- 5 MiB rejection counter.
- Library load attempt and failure counter.
- P50/P95/P99 latency by choice.
- Native RSS and allocation delta.
- OTLP collector connectivity metric.

## 9. Deployment Model

### 9.1 Docker

The primary Dockerfile builds C++23, publishes net11.0, verifies the native export,
stages the `.so`, and runs the ASP.NET runtime.

This is a strong pattern because the native artifact is produced and packaged
for the same Linux image architecture.

### 9.2 Compose

Development, staging, production, and load Compose files exist. Some repository
paths and architecture assumptions are stale or inconsistent.

Before release:

- Run `docker compose config`.
- Validate build contexts.
- Validate frontend/backend port mapping.
- Validate ARM64/x64 support.
- Add application health checks.
- Separate NGINX health from backend readiness.

### 9.3 NGINX

NGINX uses least-connections and HTTP/1.1 keepalive. Its `/health` endpoint
only verifies NGINX.

Production readiness requires:

- Backend readiness endpoint.
- Native library readiness.
- Container health checks.
- Upstream health monitoring.
- Bounded retries and timeouts.
- TLS termination.
- Request and header limits.

## 10. Recommended Architecture Evolution

### Phase 1: Stabilize

- Reconcile .NET 11 release and package toolchain.
- Remove hard-coded JWT secret.
- Fix clean-build native artifact staging.
- Add UTF-8 batch-byte limits.
- Return structured native/API errors.
- Add real backend readiness.
- Add ASan/UBSan cross-layer tests.

### Phase 2: Harden

- Create an ABI version contract.
- Add native symbol/version startup validation.
- Add NuGet/container scanning gates.
- Pin runtime image versions and architecture.
- Add crash/restart metrics.
- Standardize health and shutdown behavior.

### Phase 3: Scale

- Introduce worker replicas behind an ingress.
- Externalize configuration and secrets.
- Add cache or preallocated buffers only after profiling.
- Consider out-of-process native execution for stronger isolation.
- Add versioned gRPC or queue APIs only after a real implementation exists.

### Phase 4: TextOps Migration

- Create a separate TextOps C++23 migration plan.
- Reconcile .NET 8 to .NET 11.
- Remove macOS-only hard-coded dictionary paths.
- Stage nuspell/ICU dependencies in each platform build.
- Define independent ADRs and release targets.

## 11. Priority Backlog

| Priority | Work Item                                        | Why                                           |
| ---------| -------------------------------------------------| ----------------------------------------------|
| P0       | Reconcile production SDK baseline                | Prevent release/runtime mismatch              |
| P0       | Remove hard-coded JWT key/demo credentials       | Prevent credential compromise                 |
| P0       | Guarantee native artifact staging                | Prevent clean-build failures                  |
| P0       | Fix sentinel HTTP semantics                      | Prevent incorrect API success/error behavior  |
| P0       | Add native-ready health check                    | Prevent unhealthy instances receiving traffic |
| P1       | Implement UTF-8 batch-byte limit                 | Align batch/native security boundary          |
| P1       | Add ABI startup compatibility validation         | Prevent process crashes                       |
| P1       | Upgrade or suppress vulnerable package correctly | Eliminate known vulnerable dependency         |
| P1       | Correct Compose contexts and replica behavior    | Make deployment reproducible                  |
| P1       | Rebaseline performance evidence                  | Avoid unsupported performance claims          |
| P2       | Separate native worker process                   | Improve fault isolation                       |
| P2       | Migrate TextOps/Lexis                            | Complete repository baseline                  |
| P2       | Add SBOM and digest promotion                    | Improve supply-chain evidence                 |
| P2       | Add load, soak, and native sanitizer suites      | Detect memory and concurrency regressions     |

## 12. Decision Quality

The project has made several architecturally reasonable choices:

- C ABI over C++ interop.
- Dynamic native loading over static path assumptions.
- Strategy/factory for conversion extensibility.
- Explicit native cleanup over opaque marshalling.
- CMake for cross-platform native builds.
- OpenTelemetry across the managed boundary.
- Docker multi-stage packaging.
- Native and managed test boundaries.

The main weakness is not the choice of technologies. It is inconsistent evidence, baseline, and error semantics across components and environments. A staff-engineering roadmap should optimize for repeatability, version compatibility, security, and fail-safe behavior before further performance optimization.

## 13. Related Documents

- [HLD] (Architecture\HLD.md)
- [LLD](Architecture/LLD.md)
- [Memory ownership](Architecture/MemoryOwnership.md)
- [DLL internals](DLL_INTERNALS/README.md)
- [Sequence diagrams](Architecture/SequenceDiagram.md)
- [Deployment guide](deployment/deployment.md)
- [ADR index](adr/DECISION_LOG.md)
- [Load balancing](LoadBalancer/LOAD_BALANCER.md)
