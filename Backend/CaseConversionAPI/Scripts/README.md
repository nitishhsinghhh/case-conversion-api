# CaseConversionAPI – Infrastructure Automation

**Version:** 2.0  
**Native Engine:** C++23  
**Managed API:** .NET 11  
**Build System:** CMake  
**Containerization:** Docker  
**Observability:** OpenTelemetry + Jaeger  
**License:** Apache License 2.0

---

## 1. Overview

This repository provides automation scripts for initializing, building, running, testing, and monitoring the CaseConversionAPI platform.

The infrastructure consists of four primary shell scripts:

| Script | Responsibility |
|---|---|
| `create_structure.sh` | Initializes the repository directory hierarchy and foundational configuration. |
| `orchestrate-service.sh` | Restores, builds, publishes, and launches the .NET API. |
| `provision-telemetry.sh` | Provisions and manages Jaeger telemetry infrastructure. |
| `run-tests.sh` | Builds and executes the managed .NET test suite with native library synchronization. |

The scripts are designed to support repeatable local development and platform validation.

## 2. Technology Stack

| Component | Technology |
|---|---|
| Native engine | C++23 |
| Managed API | ASP.NET Core .NET 11 |
| Native interoperability | P/Invoke |
| Build system | CMake |
| Managed testing | .NET Test |
| Native testing | GoogleTest |
| Containerization | Docker |
| Distributed tracing | OpenTelemetry |
| Trace visualization | Jaeger |
| Automation | Bash |

## 3. Repository Structure

The intended workspace structure is:

```text
CaseConversionAPI/
│
├── CMakeLists.txt
├── README.md
├── .gitignore
│
├── CppLib/
│   ├── CMakeLists.txt
│   ├── include/
│   ├── src/
│   ├── tests/
│   ├── Scripts/
│   └── build/
│
├── DotNetAPI/
│   ├── DotNetAPI.csproj
│   ├── Program.cs
│   ├── Controllers/
│   ├── Models/
│   ├── Services/
│   ├── Middleware/
│   ├── Configuration/
│   └── Properties/
│
├── Interop/
│   ├── include/
│   └── src/
│
├── tests/
│   ├── CppTests/
│   ├── DotNetTests/
│   └── IntegrationTests/
│
├── Scripts/
│   ├── create_structure.sh
│   ├── orchestrate-service.sh
│   ├── provision-telemetry.sh
│   └── run-tests.sh
│
├── docker/
├── docs/
├── config/
├── lib/
└── .github/
    └── workflows/
```

**Note:** The bootstrap script currently creates a lowercase `scripts/` directory, while the other scripts use paths consistent with an uppercase `Scripts/` directory. Standardize this directory name before relying on the documented layout.

## 4. Prerequisites

Install the following development dependencies:

- Bash
- .NET 11 SDK and ASP.NET Core runtime
- CMake 3.25 or newer
- Clang or GCC with C++23 support
- Git
- Docker Desktop or Docker Engine
- `lsof` for port inspection
- `file` for native binary inspection
- `jq` for JSON processing

Verify the environment:

```bash
bash --version
dotnet --list-sdks
dotnet --list-runtimes
cmake --version
clang++ --version
git --version
docker --version
```

The .NET 11 SDK is required to build the managed projects. The ASP.NET Core runtime is required to execute the API.

## 5. Script Execution Workflow

### Step 1 – Initialize the workspace

```bash
chmod +x Scripts/create_structure.sh

./Scripts/create_structure.sh
```

This script:

- Validates development dependencies.
- Checks the .NET 11 SDK.
- Detects the available C++ compiler.
- Creates the repository hierarchy.
- Initializes missing configuration files.
- Preserves existing files.

**Important:** The script creates an additional `CaseConversionAPI/` directory relative to the current working directory. Run it from the intended parent directory.

### Step 2 – Build the native C++23 library

Before starting the managed API, build the native library.

```bash
cmake -S . -B CppLib/build

cmake --build CppLib/build --config Release
```

Verify that the expected native library exists:

macOS:

```bash
find CppLib/build -name 'libProcessStringDLL.dylib'
```

Linux:

```bash
find CppLib/build -name 'libProcessStringDLL.so'
```

Windows:

```powershell
Get-ChildItem CppLib/build -Recurse -Filter ProcessStringDLL.dll
```

The native library must match the operating system and architecture of the managed application.

### Step 3 – Start telemetry infrastructure

Start Jaeger:

```bash
./Scripts/provision-telemetry.sh start
```

Check status:

```bash
./Scripts/provision-telemetry.sh status
```

Open the Jaeger interface:

```text
http://localhost:16686
```

Follow logs:

```bash
./Scripts/provision-telemetry.sh logs
```

Stop telemetry:

```bash
./Scripts/provision-telemetry.sh stop
```

Default ports:

| Port | Purpose |
|---|---|
| 16686 | Jaeger UI |
| 4317 | OTLP gRPC |
| 4318 | OTLP HTTP |

The API must also be configured to export OpenTelemetry traces to the Jaeger OTLP endpoint.

### Step 4 – Build and launch the managed API

```bash
./Scripts/orchestrate-service.sh
```

The orchestration script:

1. Validates the .NET 11 runtime.
2. Restores NuGet dependencies.
3. Builds the API in Release configuration.
4. Locates the platform-specific native library.
5. Synchronizes native binaries into the managed output directory.
6. Publishes the application.
7. Starts the API.

Expected local API address:

```text
http://localhost:5000
```

Verify the OpenAPI endpoint:

```bash
curl -i http://localhost:5000/swagger/v3/swagger.json
```

**Port safety:** The current orchestration script uses `kill -9` on all processes listening on port 5000. Replace this behavior with an ownership-aware port check before running it on a machine where other services may be active.

### Step 5 – Execute managed tests

```bash
./Scripts/run-tests.sh
```

The test orchestration script:

1. Resolves the repository location.
2. Validates the .NET 11 SDK.
3. Detects the operating system.
4. Locates the native C++ library.
5. Builds the managed test project.
6. Copies the native library into the test output directory.
7. Configures the native runtime search path.
8. Executes the managed test suite.

Expected test project:

```text
tests/DotNetTests/DotNetAPI.Tests.csproj
```

The native C++ library must be built before executing the managed tests.

## 6. API Authentication

The API exposes an authentication endpoint:

```text
POST /api/Auth/login
```

Example request:

```bash
curl -X POST http://localhost:5000/api/Auth/login \
  -H "Content-Type: application/json" \
  -d '{"username":"YOUR_USERNAME","password":"YOUR_PASSWORD"}'
```

A successful response contains a JWT bearer token.

Use the token in subsequent authenticated API requests:

```http
Authorization: Bearer YOUR_TOKEN
```

Example:

```bash
curl -X POST http://localhost:5000/api/WordCase/convert \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -d '{"text":"hello world","choice":1}'
```

### Token security requirements

- Never commit JWT tokens to Git.
- Never store credentials in this README.
- Never print production tokens in CI/CD logs.
- Store signing keys in secure configuration or a secrets manager.
- Rotate exposed signing keys and invalidate affected tokens.
- Use short-lived access tokens and appropriate authorization policies.
- Avoid hardcoded development credentials in production.

## 7. Native Library Synchronization

The managed application depends on a platform-specific native binary.

| Platform | Extension |
|---|---|
| macOS | `.dylib` |
| Linux | `.so` |
| Windows | `.dll` |

The orchestration scripts search for the native library in predefined build locations.

The expected library name is:

```text
libProcessStringDLL
```

The native binary must be built for the correct architecture and must export the functions expected by the managed P/Invoke declarations.

The managed implementation marshals input with `LPUTF8Str` and passes
`Encoding.UTF8.GetByteCount(input)` as `len`. Native output is returned as
`IntPtr` and copied with `Marshal.PtrToStringUTF8`; `freeString` must then be
called exactly once for every non-null native result.

## 8. Troubleshooting

### .NET SDK not found

```bash
dotnet --list-sdks
```

Install the .NET 11 SDK if it is missing.

### Native library not found

```bash
find CppLib/build -type f \
  \( -name '*.dylib' -o -name '*.so' -o -name '*.dll' \)
```

Rebuild the native target if the expected library is missing.

### API port already in use

```bash
lsof -nP -iTCP:5000 -sTCP:LISTEN
```

Identify the owning process before stopping it.

### Docker unavailable

```bash
docker info
```

Ensure Docker Desktop or Docker Engine is running.

### Jaeger container status

```bash
docker ps -a --filter name=jaeger
```

### Test failures

```bash
dotnet test tests/DotNetTests/DotNetAPI.Tests.csproj \
  --configuration Release \
  --verbosity normal
```

Check native library discovery, runtime architecture, P/Invoke declarations, and test output for additional diagnostics.

## 9. Recommended Execution Order

For a fresh development environment:

```text
1. Validate prerequisites
       |
       v
2. Initialize repository structure
       |
       v
3. Build native C++23 library
       |
       v
4. Start Jaeger telemetry
       |
       v
5. Restore and build .NET API
       |
       v
6. Synchronize native libraries
       |
       v
7. Publish and launch API
       |
       v
8. Execute managed tests
       |
       v
9. Validate API and telemetry
```

## 10. Engineering Considerations

For production-quality infrastructure, the following improvements are recommended:

- Make all scripts idempotent.
- Avoid terminating processes that the scripts do not own.
- Pin Docker image versions instead of using `latest`.
- Validate native library architecture before synchronization.
- Separate build, publish, and run operations.
- Add structured logging and explicit exit codes.
- Keep secrets outside source control.
- Integrate automated tests into CI/CD.
- Add health checks for API and telemetry services.
- Standardize repository directory casing across operating systems.

## 11. License

Licensed under the Apache License, Version 2.0.

See the [Apache License 2.0](https://www.apache.org/licenses/LICENSE-2.0) for details.

---

**CaseConversionAPI**  
Cross-platform native and managed software engineering infrastructure.