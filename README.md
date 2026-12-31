# High-Performance String Processing: A Polyglot Architecture

A cross-platform systems engineering project exploring high-performance native execution, managed/unmanaged interoperability, deterministic memory ownership, and production-oriented service orchestration. The platform combines a C++23 processing engine with a .NET 11 REST gateway through a custom C-style ABI, supported by automated testing, containerized build infrastructure, observability, and CI/CD automation.

The platform has been modernized across its native engine, managed backend, build configuration, automated tests, container infrastructure, and developer tooling to establish a consistent C++23 and .NET 11 technology baseline.

<img width="1024" height="384" alt="API" src="Assets/logo_V1.1.png"/>

![C++ CI](https://img.shields.io/github/actions/workflow/status/nitishhsinghhh/case-conversion-api/native-engine-ci.yml?branch=main&label=Engine%3A%20Native&style=flat-square)
![.NET API Status](https://img.shields.io/github/actions/workflow/status/nitishhsinghhh/case-conversion-api/dotnet-tests.yml?branch=main&label=Gateway%3A%20.NET%2011&style=flat-square)
![.NET API Integration Tests](https://img.shields.io/github/actions/workflow/status/nitishhsinghhh/case-conversion-api/dotnet-integration-tests.yml?branch=main&label=Integration%20Tests&style=flat-square)
![Full Project Build](https://img.shields.io/github/actions/workflow/status/nitishhsinghhh/case-conversion-api/native-engine-ci_Non_DLL.yml?branch=main&label=Build%3A%20Multi-OS&style=flat-square)
![Docker Push](https://img.shields.io/github/actions/workflow/status/nitishhsinghhh/case-conversion-api/docker-hub-distribution.yml?branch=main&label=Registry%3A%20Image&style=flat-square)
![Deployment](https://img.shields.io/github/actions/workflow/status/nitishhsinghhh/case-conversion-api/production-release.yml?label=Release%3A%20v4.0.0&style=flat-square)
![Quality](https://img.shields.io/github/actions/workflow/status/nitishhsinghhh/case-conversion-api/cpp-quality-guard.yml?branch=main&label=Quality%3A%20Clang&style=flat-square)
![Telemetry E2E](https://img.shields.io/github/actions/workflow/status/nitishhsinghhh/case-conversion-api/telemetry-e2e-verification.yml?branch=main&label=Observability%3A%20E2E&style=flat-square)
![Security Audit](https://img.shields.io/github/actions/workflow/status/nitishhsinghhh/case-conversion-api/security-analysis.yml?branch=main&label=Security%3A%20CodeQL&style=flat-square)

![C++](https://img.shields.io/badge/C++-23-00599C?style=flat-square&logo=cplusplus&logoColor=white)
![.NET](https://img.shields.io/badge/.NET-11.0-512BD4?style=flat-square&logo=dotnet&logoColor=white)
![React](https://img.shields.io/badge/React-TS-61DAFB?style=flat-square&logo=react&logoColor=black)
![YAML](https://img.shields.io/badge/YAML-Config-CB171E?style=flat-square&logo=yaml&logoColor=white)
![Tests](https://img.shields.io/badge/Tests-GoogleTest-007ACC?style=flat-square&logo=google&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-Containerized-2496ED?style=flat-square&logo=docker&logoColor=white)
![CI/CD](https://img.shields.io/badge/CI/CD-GitHub%20Actions-2088FF?style=flat-square&logo=github-actions&logoColor=white)
![Telemetry](https://img.shields.io/badge/Telemetry-OpenTelemetry-F48420?style=flat-square&logo=opentelemetry&logoColor=white)
![License](https://img.shields.io/github/license/nitishhsinghhh/case-conversion-api?style=flat-square&color=blue)

![Visitors](https://api.visitorbadge.io/api/visitors?path=nitishhsinghhh/CaseConversionAPI&label=Project%20Views&countColor=%232088ff&style=flat-square)

---

## Table of Contents

* [Why This Exists](#why-this-exists)
* [Platform Modernization: C++23 & .NET 11](#platform-modernization-c23--net-11)
* [System Architecture](#system-architecture)
* [Governance and Decision Tracking](#governance-and-decision-tracking)
* [Engineering Deep Dive](#engineering-deep-dive)
  * [1. Concurrency & Thread-Safety](#1-concurrency--thread-safety)
  * [2. Design Patterns Used](#2-design-patterns-used)
  * [3. Defensive Interop Design](#3-defensive-interop-design)
  * [4. Telemetry & Observability](#4-telemetry--observability)
  * [5. Hardware-Specific Optimization (Apple M2)](#5-hardware-specific-optimization-apple-m2)
  * [6. Reliability and Fault Tolerance](#6-reliability-and-fault-tolerance)
  * [7. Native-to-Managed Memory Ownership Model](#7-native-to-managed-memory-ownership-model)
  * [8. Performance Benchmarks and Engineering Insights](#8-performance-benchmarks-and-engineering-insights)
  * [9. The Challenge of Native Compilation on Apple Silicon](#9-the-challenge-of-native-compilation-on-apple-silicon)
  * [10. Automated PR Workflow (Local Orchestration)](#10-automated-pr-workflow-local-orchestration)
  * [11. Cross-Platform Build Engineering and Validation](#11-cross-platform-build-engineering-and-validation)
  * [12. Developer Tooling Standardization and Code Quality](#12-developer-tooling-standardization-and-code-quality)
* [Quick Start](#quick-start)
  * [Prerequisites](#prerequisites)
  * [Authentication & API Contract](#authentication--api-contract)
    * [1. Obtain Bearer Token](#1-obtain-bearer-token)
    * [2. Execute Conversion](#2-execute-conversion)
  * [Run the Load-Balanced Cluster](#run-the-load-balanced-cluster)
* [Project Timeline and Roadmap](#project-timeline-and-roadmap)
* [Release and Versioning](#release-and-versioning)

[↑ Back to Top](#high-performance-string-processing-a-polyglot-architecture)

---

## Why This Exists

Most string-processing APIs are implemented entirely in managed runtimes.
This project explores a hybrid architecture where high-performance native C++23
processing is exposed safely through a modern .NET 11 web stack using a custom
C-style ABI layer.

The primary goal is to demonstrate:

* Safe managed/unmanaged interoperability
* Deterministic memory ownership
* Cross-platform native compilation
* High-concurrency REST orchestration
* Production-grade observability and deployment

---

## Platform Modernization: C++23 & .NET 11

The platform has undergone a coordinated technology modernization to align its native execution engine and managed API with current language and runtime capabilities.

Rather than treating the migration as an isolated framework upgrade, the modernization covers the complete engineering lifecycle: source configuration, compilation, interoperability, testing, containerization, CI/CD, security analysis, telemetry, and local development orchestration.

### Native Engine: C++23

The native processing engine has been migrated from C++17 to C++23.

Key changes include:

* Updated CMake configuration and C++ language-standard requirements.
* Modernized native build orchestration scripts.
* Aligned local and Docker-based compiler environments.
* Updated native unit*test and quality-validation workflows.
* Improved consistency across macOS, Linux, and Windows build targets.

### Managed Backend: .NET 11

The managed gateway and associated test projects have been upgraded to .NET 11.

Key changes include:

* Updated the API target framework and project references.
* Aligned managed test projects with the new runtime.
* Maintained the native C-style ABI integration and dynamic library-loading model.
* Updated build, restore, and test automation.
* Reviewed frontend-to-backend API integration for compatibility.

### CI/CD and Infrastructure Modernization

The migration extends across the automated delivery pipeline.

* GitHub Actions workflows updated for C++23 and .NET 11.
* Native engine compilation and quality checks modernized.
* Managed API build and integration-test pipelines updated.
* Docker build arguments, SDK images, and runtime images aligned with the new framework.
* Production release and container distribution workflows updated.
* Security analysis and telemetry verification workflows modernized.
* Cache maintenance and full-stack orchestration scripts aligned with the updated build environment.

### Developer Experience

The project also improves local engineering workflows through workspace bootstrap scripts, native and managed service orchestration, frontend execution automation, and documentation for build and backend scripts.

The result is a consistent technology baseline across development, automated validation, container packaging, and deployment.

---

## Long-Term Platform Vision

While the current implementation focuses on string transformation and spell-check processing, the broader architectural goal of this project is to establish a reusable high-performance text and document-processing platform capable of supporting significantly more complex workloads in the future.

The current processing engine intentionally remains lightweight because the primary engineering objective is validating the underlying interoperability architecture, deterministic memory ownership model, cross-platform ABI boundary, and production-grade orchestration pipeline that will later support more computationally intensive processing systems.

This architecture is designed to evolve toward workloads such as:

* Large-scale document transformation pipelines
* Tokenization and parsing engines
* Grammar and spell-analysis systems
* Streaming text-processing workflows
* Unicode normalization and encoding conversion
* Search indexing and text extraction
* Structured document ingestion (PDF/DOCX/TXT)
* SIMD-accelerated string and buffer operations
* Plugin-based native processing modules
* Distributed background processing pipelines

The native C++ execution layer provides deterministic control over memory ownership, allocation behavior, and low-level processing pipelines, while the managed .NET orchestration layer provides platform portability, observability, authentication, deployment orchestration, and API lifecycle management.

Rather than optimizing specifically for simple case conversion, the project focuses on validating a scalable polyglot execution architecture intended for future high-throughput document and text-processing systems.

---

## System Architecture

This project is built to safely expose high-performance C++ logic to a managed .NET web stack. We focus on a clear separation between native processing, API orchestration, and frontend delivery to keep the native code fast and the web layer stable.

* The Engine (C++23): This is our performance core. It uses Strategy and Factory patterns so we can add new processing logic without touching the core engine.

* The Bridge (C-style ABI): Since .NET cannot communicate directly with C++ classes, we built a custom wrapper. It defines a clear memory contract (who allocates, who frees) to prevent memory leaks across the native-managed boundary.

* The Gateway (.NET 11): Our REST API orchestration layer. We use Dynamic P/Invoke to load the native engine at runtime, making the service platform-agnostic and easy to deploy across operating systems. The managed layer also utilizes the Singleton pattern for shared runtime services such as native library loaders, configuration providers, and telemetry orchestration to ensure centralized lifecycle management and reduced allocation overhead under high concurrency.

* The Frontend (React/TS): A type-safe UI built on Vite. We prioritized sub-second reload times to keep the frontend development loop as fast as the backend.

* The Pipeline (Docker): A multi-stage orchestration pipeline supporting immutable deployments. We build the binary once and promote the same artifact from Development to Production, ensuring environmental consistency and deployment reproducibility.

![alt text](Assets/Arch_V1.3.png)

---

## Governance and Decision Tracking

This project follows a strict **Architectural Decision Log (ADL)** to document the strategic reasoning behind our technical choices. This ensures long-term maintainability and provides a clear audit trail for the system's evolution.

**[View the Full Architectural Decision Log (ADL) →](Docs/adr/DECISION_LOG.md)**

---

### CI/CD & Deployment Pipeline

```mermaid
graph TD

    %% =========================
    %% LOCAL DEVELOPMENT
    %% =========================
    subgraph Local_Development
        A[M2 MacBook Air / ARM64 Workstation]
        A -->|git push| B(GitHub Repository)
    end

    %% =========================
    %% CI/CD ORCHESTRATION
    %% =========================
    subgraph GitHub_Actions_CI_CD
        B --> C{GitHub Actions Pipeline}

        %% Native Builds
        C --> D1[macOS Native Build<br/>Clang + CMake]
        C --> D2[Linux Cross Build<br/>GCC + Docker]
        C --> D3[Windows Cross Build<br/>MinGW + Docker]

        %% Managed + Frontend
        C --> E1[.NET 11 Gateway Build]
        C --> E2[React/TS Frontend Build]

        %% Validation
        D1 --> F
        D2 --> F
        D3 --> F
        E1 --> F
        E2 --> F

        F[Integration + ABI Validation]

        %% Quality & Security
        F --> G1[GoogleTest / Integration Tests]
        F --> G2[Clang Quality Guard]
        F --> G3[CodeQL Security Scan]
        F --> G4[Telemetry E2E Verification]

        %% Packaging
        G1 --> H[Multi-Stage Docker Build]
        G2 --> H
        G3 --> H
        G4 --> H

        %% Registry
        H --> I[GHCR.io / Docker Hub Registry]

        %% Release
        I --> J[Semantic Version Release Pipeline]
    end

    %% =========================
    %% DEPLOYMENT RUNTIME
    %% =========================
    subgraph Production_Runtime
        J --> K[NGINX Layer 7 Load Balancer]

        K --> L1[Backend Replica 1]
        K --> L2[Backend Replica 2]
        K --> L3[Backend Replica 3]
        K --> L4[Backend Replica 4]

        %% Native Engine
        L1 --> M[Native C++23 Engine]
        L2 --> M
        L3 --> M
        L4 --> M

        %% Observability
        L1 --> N[OpenTelemetry Collector]
        L2 --> N
        L3 --> N
        L4 --> N

        N --> O[Jaeger Distributed Tracing]
    end

    %% =========================
    %% CACHE & MAINTENANCE
    %% =========================
    subgraph Infrastructure_Maintenance
        P[Daily Cache Cleanup Workflow]
        P --> Q[GitHub Cache Lifecycle Management]
    end
```

[↑ Back to Top](#high-performance-string-processing-a-polyglot-architecture)

**[Read the Full Deployment & Infrastructure Guide→](Docs/deployment/deployment.md)**

---

## Technical Documentation

| Document                                                  | Focus                                                      | Target Audience              |
|-----------------------------------------------------------|------------------------------------------------------------|----------------------------- |
| [Architecture Decisions](Docs/adr/DECISION_LOG.md)        | Architectural rationale behind P/Invoke and NGINX design   | Architects / Technical Leads |
| [Performance Report](Docs/performance/PERFORMANCE.md)     | Stress testing, soak testing, and throughput analysis      | QA Engineers / DevOps        |
| [Deployment Guide](Docs/deployment/deployment.md)         | Multi-stage Docker deployment and orchestration            | SREs / Platform Engineers    |
| [Release Process](Docs/releases/RELEASING.md)             | Semantic Versioning and release optimization strategy      | Release Managers             |
| [Load Balancer Guide](Docs/LoadBalancer/LOAD_BALANCER.md) | NGINX Layer 7 routing, scaling, and traffic orchestration  | SREs / Platform Engineers    |
| [DLL Internals](Docs/DLL_INTERNALS/README.md)             | Native interop, DLL lifecycle, and memory ownership model  | Systems / Backend Engineers  |

---

## Infrastructure Maintenance

To maintain predictable CI/CD performance and remain within GitHub’s 10GB cache quota, the project implements an automated cache lifecycle management workflow for C++ and .NET build artifacts.

### Stale Cache Purge

* **Retention Policy:** Cache entries that have not been accessed for 7 consecutive days are automatically removed to preserve active storage capacity.

* **Operational Rationale:** Native compilation artifacts and container layers consume significant storage space. Proactive cache eviction prevents GitHub from automatically purging frequently used caches when storage thresholds are exceeded, ensuring stable and predictable build performance.

* **Execution Schedule:** The cleanup workflow executes daily at 18:30 UTC (00:00 IST) during low-development activity periods to minimize interference with active CI/CD operations.

* **Observability & Auditability:** The workflow emits structured JSON logs for traceability and operational auditing. These logs can also be integrated into external monitoring or storage analytics dashboards.

* **Operational Status:** ![Cache Cleanup](https://img.shields.io/github/actions/workflow/status/nitishhsinghhh/case-conversion-api/cleanup-cache.yml?branch=main&label=Cache%20Management&style=flat-square)

---

## Components

The system architecture is divided into distinct functional layers, each optimized for a specific responsibility within the request-processing lifecycle.

### 1. Core Logic: Native Conversion Engine

The native engine serves as the high-performance execution core of the platform, encapsulating the string transformation and spell-check processing logic.

* **Implementation:** Developed in C++23 using the Strategy and Factory patterns to support modular algorithm selection and extensibility.
* **Build System:** Managed through CMake to generate platform-specific shared libraries:
  * Windows → `ProcessStringDLL.dll`
  * macOS → `ProcessStringDLL.dylib`
  * Linux → `ProcessStringDLL.so`

#### Native Build Orchestration

To maintain deterministic CI/CD behavior across platforms, the project uses a centralized orchestration script. The workflow performs native compilation on macOS while delegating Linux and Windows builds to containerized toolchains.

[Orchestrator Script](Backend/CaseConversionAPI/CppLib/Scripts/orchestrate-native.sh)

```Bash
# LOCAL MACOS BUILD ---
NATIVE_SCRIPT_REL="Backend/CaseConversionAPI/CppLib/Scripts/orchestrate-native.sh"
```

#### Multi-Platform Docker Toolchain

The cross-compilation environment is encapsulated in a multi-stage Dockerfile. This ensures that the Linux .so and Windows .dll (via MinGW) are built in a clean, reproducible environment before being exported back to the host.

```Bash
# DOCKER CROSS-BUILD (LINUX & WINDOWS) ---
DOCKERFILE_PATH="Backend/CaseConversionAPI/CppLib/Scripts/Dockerfile"
```

| Target | Format   | Toolchain      | Environment          |
|--------|----------|----------------|--------------------  |
| macOS  | `.dylib` | Clang / CMake  | Local M2 (Native)    |
| Linux  | `.so`    | GCC / CMake    | Docker (Ubuntu)      |
| Windows| `.dll`   | MinGW / CMake  | Docker (Cross-Build) |

#### Master Native Build Orchestration

To maintain deterministic behavior and enforce environmental uniformity across platforms, the project utilizes a centralized cross-platform build orchestration loop. This engine strategically splits target environments between the host operating system and virtualized container boundaries:

* Unified Binary Management Loop: Host System Optimization (macOS ARM64): Directly compiles platform-native Mach-O binaries (.dylib) leveraging local Clang toolchains to guarantee physical Apple Silicon P-Core alignment.

* Containerized Cross-Compilation (Linux & Windows): Spins up a dedicated multi-stage cross-build Docker container to produce Linux ELF binaries (.so via GCC) and Windows Portable Executables (.dll via MinGW), ensuring build environments remain isolated and reproducible.

* Automated Lifecycle Extraction: Hooks into the container boundary post-build via virtual image layers, cleanly extracts target binaries directly into localized unmanaged workspace subdirectories (/build/*), and purges transient builder containers immediately to minimize disk footprints.

[Master Orchestrator Script](Backend/CaseConversionAPI/CppLib/Scripts/orchestrate-native-docker.sh)

### 2. Managed Gateway: .NET REST API

The .NET 11 API layer functions as the managed orchestration boundary between the native C++ execution engine and external client applications.

* **Interoperability:** Utilizes Dynamic P/Invoke with custom marshalling logic to invoke exported native functions through a stable C-style ABI interface.
* **API Surface:** Exposes standardized RESTful endpoints (e.g., `/api/WordCase/convert`) designed for secure, high-concurrency request processing.
* **Runtime Architecture:** Implements Singleton-based service orchestration for shared runtime components such as native library loaders, telemetry providers, and configuration management.
* **Deployment Lifecycle:** Managed through the standard `dotnet` CLI and integrated into a staged Docker-based CI/CD deployment pipeline.

### 3. Presentation Layer: Modern Web Interface

The frontend layer provides a responsive, type-safe interface optimized for low-latency interaction and real-time processing feedback.

* **Frontend Stack:** Built with Vite, React, and TypeScript to enforce strict type safety, predictable state management, and rapid development iteration cycles.
* **Service Communication:** Consumes the .NET REST API to deliver high-performance string transformation and spell-check services to end users.
* **Optimized Delivery:** Compiled using `npm run build` into a lightweight static distribution (`dist/`) suitable for containerized deployment and edge-network hosting.

---

## Engineering Deep Dive

### 1. Concurrency & Thread-Safety

In a high-throughput REST environment, thread safety is critical. The integration layer is engineered around deterministic execution, reentrant native processing, and isolated memory ownership to ensure stable behavior under extreme concurrency.

* Stateless Execution: The native C++ engine is fully stateless. Every invocation of processStringDLL operates on independent stack and heap allocations, allowing the .NET ThreadPool to execute concurrent P/Invoke calls safely without shared-state contention.

* Reentrant Native Design: The library is completely reentrant and avoids global variables, mutable static state, and shared runtime buffers. This eliminates race conditions and enables safe parallel execution across multiple worker threads.

* Thread-Safe Marshalling: All data crossing the managed/unmanaged ABI boundary is deep-copied before processing. This guarantees that memory owned by one execution context cannot be mutated by another concurrent request.

* Singleton-Orchestrated Runtime Services (.NET 11): The managed gateway uses Singleton-scoped infrastructure services for shared orchestration concerns such as telemetry pipelines, configuration management, native library loading, and lifecycle coordination. This minimizes runtime allocation overhead while preserving thread-safe access patterns within the ASP.NET Core hosting model.

* Concurrency Isolation: Each request maintains an isolated execution path from HTTP ingress to native processing and response serialization. No shared mutation occurs between concurrent requests, enabling predictable scaling behavior under sustained load.

### 2. Design Patterns Used

The system applies multiple architectural and behavioral design patterns to maintain modularity, extensibility, and deterministic resource management across both native and managed runtimes.

#### Architectural and Interop Patterns

* Adapter Pattern (Interop Marshalling): The interoperability layer adapts managed .NET types into the stable C-style ABI exposed by the native engine. This isolates marshaling concerns and allows both runtimes to evolve independently while preserving a consistent integration contract.

* Proxy Pattern (Native Service Access): The managed ProcessStringService acts as a proxy for the native execution engine, encapsulating dynamic library loading, symbol resolution, marshaling, and invocation details while exposing a clean service interface to consumers. Controls access to the native engine and hides native invocation details.

* Facade Pattern: The managed ProcessStringService acts as a proxy for the native processing engine. It encapsulates platform-specific library loading, symbol resolution, marshaling, and execution concerns while exposing a clean, idiomatic C# interface to application consumers. Provides a unified interface over validation, telemetry, native execution, and error handling.

* Ports and Adapters (Hexagonal Architecture): The managed service layer defines stable application contracts while native processing engines, telemetry providers, and API endpoints act as interchangeable adapters around the core business workflow.

* Dependency Injection Pattern: ASP.NET Core's built-in IoC container is used to manage service lifetimes, dependency graphs, and runtime composition of telemetry, configuration, authentication, and native orchestration services.

#### Behavioral and Execution Patterns

* Strategy Pattern: Encapsulates individual string transformation algorithms behind a common interface, enabling runtime selection of conversion behaviors without modifying the execution pipeline.

* Factory Pattern: Centralizes strategy creation and decouples the client layer from concrete implementation details, simplifying extensibility and reducing dependency coupling.

* Template Method Pattern: Request execution follows a predefined workflow while allowing validation, telemetry, and processing stages to evolve independently.

* Request Dispatcher: The managed orchestration layer coordinates validation, strategy selection, execution, and response generation between managed and unmanaged runtimes.

* Circuit Breaker Pattern (Fault Tolerance): Implemented within the managed gateway to protect the ASP.NET Core host process. By monitoring native execution health, the circuit breaker can preemptively "trip" during native heap exhaustion or engine instability, preventing cascading failures and ensuring a deterministic fallback path.

#### Resource Ownership & Memory Management

* RAII (Resource Acquisition Is Initialization): Applied throughout the C++23 engine to guarantee deterministic cleanup of unmanaged resources through scoped object lifetimes and automatic destructor execution.

* Rule of Five / Move Semantics: The native engine implements ownership-aware resource management through the Rule of Five. Classes such as `ConversionResult`, which manage dynamically allocated buffers, explicitly define copy constructors, move constructors, copy assignment operators, move assignment operators, and destructors to maintain deterministic ownership semantics. Deep-copy operations ensure safe duplication of unmanaged memory when ownership must be shared, while move operations transfer buffer ownership without additional allocations or memory copies. This reduces heap overhead during high-frequency processing, prevents double-free conditions, and guarantees predictable resource lifecycles across the native-to-managed interoperability boundary.

* Ownership Wrapper: ConversionResult encapsulates unmanaged buffer ownership behind a deterministic RAII interface, preventing raw pointer propagation throughout the native execution pipeline.

* IDisposable / SafeHandle Pattern (.NET): The managed layer uses IDisposable, try/finally, and SafeHandle-oriented cleanup semantics to ensure deterministic release of unmanaged buffers and native library handles acquired through P/Invoke.

#### ABI Stability & Deployment Architecture

* Symbol Visibility Control (ABI Boundary Management): Platform-specific export controls expose only the intended public ABI surface while hiding internal implementation details. Combined with extern "C" exports, this ensures stable symbol resolution and cross-platform interoperability across Windows, Linux, and macOS.

* Replica Isolation Architecture: Service replicas operate independently behind the load balancer, preventing localized failures from propagating across the wider system.

* Singleton Pattern (.NET 11): Shared infrastructure services such as telemetry providers, configuration loaders, native library managers, and orchestration services are registered as Singleton instances within the ASP.NET Core dependency injection container to ensure centralized lifecycle control and reduced allocation overhead.

### 3. Defensive Interop Design

The interoperability layer between .NET 11 and the native C++23 engine is engineered as a defensive execution boundary designed to preserve managed runtime stability under all failure scenarios. The native boundary validates inputs, translates recoverable native errors into structured responses, and defines explicit memory ownership. Because native execution occurs in-process, unrecoverable native faults can still terminate the managed host. Stronger fault isolation would require an out-of-process execution boundary.

* The Sentinel Pattern: Instead of returning null pointers or allowing unhandled SEH exceptions to cross the ABI boundary, the native engine returns deterministic sentinel responses (e.g., ERROR_BUFFER_OVERFLOW_LIMIT_5MB). The .NET layer performs controlled validation against these responses and maps them into managed exceptions such as ArgumentException, SecurityException, or standardized HTTP error responses.

* Security Gating: A hard-coded 5MB payload ceiling is enforced directly at the native DLL entry point. This acts as a defensive circuit breaker against malformed payloads, uncontrolled heap allocation, and potential Denial-of-Service (DoS) attempts targeting unmanaged memory exhaustion.

* ABI Boundary Validation: All inbound parameters crossing the managed/unmanaged boundary undergo strict validation before native execution begins. This includes null checking, conversion option validation, payload size verification, and telemetry identifier integrity checks.

* Deterministic Memory Ownership: The interop layer follows a clearly defined ownership contract in which native memory allocation and managed disposal responsibilities are explicitly separated. This prevents double-free conditions, dangling pointers, and allocator mismatch issues across runtime boundaries.

* Crash Containment Strategy: Native allocation failures, invalid state transitions, and internal processing faults are intercepted within the unmanaged layer and converted into controlled failure responses. This prevents native exceptions from destabilizing the ASP.NET Core host process.

* Cross-Platform ABI Stability: The exported extern "C" interface maintains deterministic binary compatibility across Clang, GCC, and MinGW toolchains, ensuring consistent marshaling behavior between macOS, Linux, and Windows deployment environments.

### 4. Telemetry & Observability

The platform integrates OpenTelemetry (OTLP) to provide end-to-end distributed tracing across the managed .NET runtime, native C++ execution layer, and containerized deployment environment. The observability pipeline is designed to maintain full request correlation across interop boundaries for rapid diagnostics and production-grade monitoring.

* Distributed Trace Propagation: W3C Trace Context identifiers are propagated from the ASP.NET Core request pipeline into the native C++ execution layer, enabling complete trace continuity across managed and unmanaged runtimes.

* Native Error Correlation: Allocation failures, strategy initialization faults, sentinel-triggered exceptions, and interop validation failures are emitted as correlated telemetry events, allowing precise root-cause analysis within Jaeger.

* OpenTelemetry Integration (.NET 11): The managed gateway uses OpenTelemetry instrumentation for request tracing, execution timing, service correlation, and runtime diagnostics while exporting telemetry through OTLP-compatible collectors.

* Centralized Observability Pipeline: Telemetry data is aggregated through the OTLP collector and visualized in Jaeger, enabling real-time inspection of request flow, latency distribution, service dependencies, and failure propagation.

* Low-Overhead Instrumentation: The tracing pipeline is engineered to minimize runtime overhead during high-concurrency execution, ensuring observability does not materially impact throughput or latency characteristics.
Operational Endpoints:
  * Jaeger UI Dashboard: <http://localhost:16686>
  * OTLP gRPC Endpoint: <http://localhost:4317>

* Production Diagnostics: Distributed tracing enables rapid identification of performance bottlenecks, native execution hotspots, interop failures, and container-level service degradation during sustained load conditions.

> **Architecture Note:** OpenTelemetry acts as the standardized instrumentation factory that builds and emits the data metrics from within the C# codebase, while Jaeger acts as the visual dashboard backend that aggregates those metrics into a readable timeline.

#### Managed-to-Native Latency Breakdown (Jaeger Trace)

The trace demonstrates a complete managed-to-native execution flow during a single HTTP request. The parent span captures the full lifecycle of the HTTP request inside the .NET gateway, while nested internal spans isolate key stages of execution, including native library loading and C++ computation.

As shown in the trace, the request begins with the ASP.NET Core server span for POST /api/WordCase/convert with a total duration of 463.01ms. Within this lifecycle, the most significant overhead is observed in NativeLibrary.Load, which accounts for approximately 408.65ms, representing the initial dynamic loading cost of the native .dylib dependency.

Following library resolution, the managed-to-native transition occurs via the native.processString span, which confirms successful context propagation across the boundary. The actual native C++ execution is extremely efficient, completing in approximately 61µs, with an internally measured execution time of ~0.033ms, indicating near-instantaneous compute performance once the library is loaded.

![Jaeger Distributed Trace](Assets/jagger_V1.3.png)

### 5. Hardware-Specific Optimization (Apple M2)

The execution model is explicitly tuned for Apple Silicon, with optimization strategies focused on maximizing Performance Core utilization, minimizing scheduler contention, and preserving deterministic memory behavior under sustained high-concurrency workloads.

* **P-Core Saturation:** MaxDegreeOfParallelism is intentionally capped at 4, aligning execution with the Apple M2’s four high-performance cores. The runtime currently limits configured parallelism to four workers for predictable resource usage on the development machine. This does not guarantee execution exclusively on Apple Silicon Performance Cores; processor scheduling and core affinity remain operating-system concerns.

* Controlled Parallelism Model: Even when deployed inside high-core-count environments such as Intel Xeon or AMD EPYC servers, the runtime currently preserves the fixed parallelism ceiling of four execution threads. This maintains predictable scheduling behavior and avoids uncontrolled thread amplification, though adaptive scaling remains a planned future enhancement.

* Hybrid-Architecture Awareness: The execution strategy is optimized specifically for heterogeneous CPU architectures where Performance and Efficiency cores coexist. By favoring P-Core affinity, the system minimizes scheduler-induced latency variance commonly observed in hybrid-core systems under sustained load.

* Double-Lock Memory Safety: - The runtime enforces a two-tier memory safety model designed to protect both managed and unmanaged memory regions:
  * Global Managed Ceiling: A 20MB batch-processing ceiling prevents excessive Unified Memory pressure and reduces the likelihood of SSD swap activation on 8GB Apple Silicon systems.

  * Native Allocation Ceiling: A strict 5MB unmanaged payload limit is enforced at the DLL boundary to mitigate buffer overflow risks and prevent uncontrolled native heap growth.
* Contention-Free Buffering: The managed orchestration layer utilizes `ConcurrentBag<T>` for parallel result aggregation, eliminating the synchronization bottlenecks and lock contention commonly associated with shared `List<T>` mutation under multi-threaded workloads.

* P-Core Optimized Execution Affinity: The scheduling model minimizes OS-level load balancing across Efficiency Cores by maintaining execution affinity toward high-performance compute paths. This reduces the probability of priority inversion and improves latency consistency during sustained concurrent execution.

* Low-Latency Throughput Stability: Hardware-aware orchestration enables the platform to maintain stable throughput and predictable latency characteristics during long-duration stress workloads while operating within the thermal and memory constraints of consumer-grade ARM64 hardware.

### 6. Reliability and Fault Tolerance

The platform is engineered around a fail-safe execution model designed to preserve runtime stability under malformed input, unmanaged allocation failures, and high-concurrency edge conditions. Native failures are isolated at the interoperability boundary and translated into deterministic managed responses to prevent process-level instability.

| Failure Scenario    | Native C++ Sentinel              | Managed .NET Response   | Architectural Significance                                  |
|-------------------- |----------------------------------|-------------------------|-------------------------------------------------------------|
| Payload > 5MB       | ERROR_BUFFER_OVERFLOW...         | 413 Payload Too Large   | Prevents heap-based DoS attacks.                            |
| Invalid Option      | ERROR_INVALID_CONVERSION...      | 400 Bad Request         | Validates Enum integrity at the ABI boundary.               |
| Null Reference      | ERROR_NULL_INPUT                 | 400 Bad Request         | Defensive guard against malformed P/Invoke calls.           |
| Heap Exhaustion     | FATAL_ALLOCATION_FAILURE         | 500 Internal Error      | Traps std::bad_alloc before process termination.            |
| Malformed ID        | ERROR_MALFORMED_TRACE_ID         | 400 Bad Request         | Protects telemetry buffers from overflow.                   |

### 7. Native-to-Managed Memory Ownership Model

To maintain a near zero-leak execution profile under sustained high concurrency, the platform implements a tiered memory ownership architecture that defines explicit allocation, transfer, and disposal responsibilities across the managed/unmanaged boundary. This model enables deterministic cleanup semantics while preserving the performance advantages of native C++23 move operations.

#### Tier 1: Native RAII & Rule of Five (Internal Resource Sovereignty)

The native C++23 engine governs its internal memory lifecycle using RAII principles and explicit Rule of Five implementations. This ensures unmanaged resources remain deterministic, exception-safe, and ownership-aware before crossing the ABI boundary.

* Invariant Protection: Explicit move/copy constructors and assignment operators prevent double-free conditions, dangling pointers, and invalid ownership transfer during high-frequency strategy execution.

* Move-Semantic Optimization: Large string buffers are transferred using C++23 move semantics to eliminate unnecessary heap duplication and reduce allocation overhead under parallel workloads.

* Scoped Resource Lifetime: Internal buffers, conversion strategies, and execution resources are automatically reclaimed through deterministic destructor execution tied to object scope.

#### Tier 2: Stable C-Style ABI Boundary (Interop Transfer Layer)

The interoperability layer exposes a stable extern "C" ABI to bridge managed .NET execution with the native engine while avoiding allocator mismatch risks across runtimes and toolchains.

* Deterministic Ownership Transfer: The native engine allocates and returns an owned char* result buffer to the managed runtime, defining a precise ownership transition point between C++ and .NET.

* Allocator Isolation: Memory allocation and deallocation responsibilities remain bound to the originating runtime, preventing cross-runtime heap corruption and undefined allocator behavior.

* Cross-Platform ABI Consistency: The exported interface maintains deterministic binary compatibility across Clang (macOS), GCC (Linux), and MinGW (Windows) toolchains.

#### Tier 3: Managed Runtime Orchestration (.NET 11)

The ASP.NET Core gateway assumes responsibility for marshaling, lifecycle management, and deterministic release of unmanaged buffers after native execution completes.

* Marshalling Integrity: The managed layer receives the native IntPtr, converts it into a managed System.String, and isolates the result from unmanaged memory before disposal occurs.

* Deterministic Cleanup Semantics: Native allocations are released through exported cleanup delegates using try/finally, IDisposable, and SafeHandle-oriented disposal patterns to guarantee resource reclamation even during exception paths.

* Container Memory Stability: Deterministic disposal prevents unmanaged Resident Set Size (RSS) growth during long-duration stress workloads and sustained containerized execution.

Engineering Insight: This ownership architecture eliminates allocator ambiguity and significantly reduces the risk of double-delete conditions, dangling references, and unmanaged memory leaks. The native runtime governs object state and allocation semantics, while the managed runtime governs result marshaling and final disposal after the execution context exits.
The result is a deterministic interoperability model capable of sustaining extreme request concurrency while maintaining stable memory characteristics across macOS, Linux, and Windows deployment environments.

[↑ Back to Top](#high-performance-string-processing-a-polyglot-architecture)

### 8. Performance Benchmarks and Engineering Insights

This engine is engineered for high-density concurrent processing and long-duration workload stability, successfully completing a 1.5 million request endurance test without measurable throughput degradation during the execution window. The benchmark environment was executed on an Apple M2 (8-Core, 8GB Unified Memory) platform optimized for P-Core aligned execution.

| Load Profile    | Iterations | VUs | Throughput    | p95 Latency  | Operational Status              |
|-----------------|------------|-----|---------------|--------------|---------------------------------|
| Cold Start      | 100        | 1   | ~1,200 RPS    | < 1ms        | JIT & Memory Initialization     |
| Baseline        | 1,000      | 4   | 4,526 RPS     | 1.82ms       | Perfect P-Core alignment        |
| Peak Efficiency | 1,000,000  | 8   | 7,242 RPS     | 2.66ms       | Full Hardware Saturation        |
| Endurance       | 1,500,000  | 100 | 7,067 RPS     | 41.0ms       | Long-duration stability         |

#### Key Performance Drivers

* Core Scaling Efficiency: Scaling from 4 to 8 VUs produced a 44% throughput increase, demonstrating efficient saturation of the Apple M2 Performance Cores while avoiding the scheduling overhead commonly observed in managed runtimes.

* Zero-Failure Reliability: The platform maintained a 100% success rate across more than 3 million total requests. Stable Resident Set Size (RSS) metrics throughout the 1.5M-request endurance run validate the effectiveness of the Native RAII lifecycle and managed/unmanaged memory orchestration under sustained stress conditions.

* Real-World User Capacity: At a sustained throughput of 7,067 RPS, a single deployment instance can theoretically support approximately 35,000 active client sessions under a synthetic workload model using a 5-second industry-standard client think time.

* Sustained Velocity: High-frequency processing maintained an average peak response time of 1.13ms. Even under maximum stress conditions (100 VUs), p95 latency remained at 41ms, well below the widely accepted “instant-response” threshold of 100ms.

* Engineering Insight: Although the broader ecosystem spans approximately 194k lines of code, nearly 60% of the authored logic resides within the native C++ engine. This architectural emphasis on native execution paths preserves ABI stability, minimizes managed-runtime overhead, and enables deterministic high-throughput string processing.

* Sustained Throughput Under Concurrent Load: The platform sustained an average processing density of approximately 424k operations per minute, peaking near 434k operations per minute during high-concurrency bursts. This level of throughput enables near-real-time ETL and transformation workloads on consumer-grade ARM64 hardware.

[View Full Performance Logs & Scaling Data](Docs/performance/ITERATIONS/README.md)

### 9. The Challenge of Native Compilation on Apple Silicon

Building cross-platform native binaries on modern Apple Silicon systems (M1/M2/M3) introduces several platform and toolchain compatibility constraints that make unified native compilation significantly more complex than a traditional single-platform build workflow.

* The Mach-O vs. ELF vs. PE Barrier: macOS uses the Mach-O executable format, Linux uses ELF, and Windows uses PE (Portable Executable). Native Clang toolchains on macOS are tightly coupled to the Apple SDK and linker environment. While cross-compilers are available, they frequently require dedicated sysroots and platform-specific runtime libraries to correctly resolve Linux and Windows headers, linkers, and binary dependencies.

* Instruction Set Divergence: Apple M-series processors operate on the ARM64 (AArch64) architecture, whereas most production-grade Linux servers still target x86_64 (Intel/AMD). As a result, building a Linux .so inside a standard Docker container on macOS will often generate ARM64 binaries by default. Producing x86_64-compatible artifacts requires either QEMU-based emulation or dedicated cross-compilation toolchains such as x86_64-linux-gnu-gcc, both of which introduce additional orchestration and maintenance complexity.

* Docker's Virtualization Layer: Docker Desktop on macOS operates within a lightweight Linux virtual machine rather than directly on the host operating system. Consequently, containers have no direct access to Apple system frameworks, native SDKs, or Mach-O build tooling. This architectural separation prevents macOS .dylib binaries from being compiled entirely within Docker-based Linux environments.

* Hybrid Build Orchestration Strategy: To address these constraints, the project adopts a hybrid orchestration model. Native macOS .dylib artifacts are compiled directly on the Apple Silicon host using Clang and the Apple SDK, while Linux (.so) and Windows (.dll) targets are generated inside isolated Docker-based cross-compilation environments. This approach preserves platform correctness, reproducibility, and CI/CD consistency across all supported operating systems.

**Architectural Solution:**
We solved this by using a Hybrid Orchestration Strategy. The Mac host handles the .dylib (Native M2 P-Core optimization), while the Docker VM handles the Linux and Windows toolchains in an isolated, reproducible environment.

[Native Build Orchestration](Backend/CaseConversionAPI/CppLib/Scripts/orchestrate-native-docker.sh)

### 10. Automated PR Workflow (Local Orchestration)

To maintain architectural integrity and enforce standardizations across the polyglot codebase, the project utilizes a custom GitHub PR Automator ([gh-automate.sh](Scripts/gh-automate.sh). This tool abstracts the complexity of branch management, CI/CD monitoring, and administrative merging into a single execution context.

#### Workflow Features

* Atomic Standardization: Automatically stages all metadata and core changes to ensure documentation never drifts from implementation layers.

* Asynchronous Integration Initialization: Pauses for 30 seconds following PR registration to allow remote webhooks and GitHub Actions virtual runners to establish and instantiate workflow instances before making telemetry calls.

* Live Telemetry Stream Gating: Leverages the GitHub CLI engine to track raw status checks (Actions, CodeQL analysis, and Security Audits). It runs an ongoing verification loop until remote runners publish initial states, then streams updates directly to the developer's terminal.

* Interactive Administrative Gate: Pauses execution after the monitoring stream finishes, prompting the operator for confirmation. This ensures a developer explicitly verifies the health of the pipeline before running administrative merges.

* Administrative Cleanup: Executes squash-merges through administrative bypass routes, deletes the tracking branch on the remote repository, and cleans up local references to maintain a clean, linear Git history.

#### Execution Sequence & Terminal Gating

The script automatically blocks upstream merging until all checks return healthy, requiring a manual [Enter] checkpoint acknowledgment to commit changes to the main branch.

#### Usage

```Bash
./Scripts/gh-automate.sh <branch-name> "<message>"
```

### 11. Cross-Platform Build Engineering and Validation

Beyond application-level functionality, the platform emphasizes deterministic cross-platform native build engineering and runtime verification across heterogeneous operating systems and toolchains.

The native orchestration pipeline is designed to validate not only successful compilation, but also runtime compatibility, artifact integrity, and execution correctness across all supported targets.

#### Multi-Platform Native Validation

The build system produces and validates platform-native shared libraries for:

| Platform | Artifact | Toolchain               |
| -------- | -------- | ----------------------- |
| macOS    | `.dylib` | Clang / Apple SDK       |
| Linux    | `.so`    | GCC / CMake             |
| Windows  | `.dll`   | MinGW Cross-Compilation |

To ensure runtime correctness rather than simple compilation success, Windows-native GoogleTest executables are executed through Wine-based compatibility validation directly from Linux container environments.

```Bash
===== Running Windows GoogleTests via Wine =====
wine64 ./runTests.exe
```

This validation layer confirms:

* successful PE executable generation
* runtime dependency correctness
* exported symbol integrity
* cross-platform ABI compatibility
* automated Windows test execution

This approach provides significantly stronger guarantees than cross-compilation alone by validating the produced Windows binaries under execution conditions rather than merely verifying linker success.

## 12. Developer Tooling Standardization and Code Quality

The project follows a standardized engineering approach across native source code, build orchestration, automation scripts, and developer workflows.

The objective is to maintain consistent code quality, predictable execution behavior, and maintainable tooling across the entire polyglot codebase.

### C++ Source Code Standardization

Native C++ source files and headers follow a consistent formatting convention to improve readability, maintainability, and review quality.

Key practices include:

* Standardized formatting of C++ source and header files.
* Consistent indentation, whitespace, and brace placement.
* Improved readability of declarations, implementations, and class interfaces.
* Consistent organization of includes and source-level documentation.
* Formatting compatibility with automated Clang tooling.

### Shell Script Standardization

Build orchestration and automation scripts follow consistent Bash formatting and structural conventions.

Standardization covers:

* Consistent indentation and code layout.
* Structured configuration and variable declarations.
* Standardized comments and section separators.
* Consistent logging and error-handling conventions.
* Predictable script organization and execution flow.

### Developer-Friendly CLI Interfaces

Automation scripts provide standardized command-line interfaces to improve usability and operational safety.

Supported execution options include:

| Option | Purpose |
|---|---|
| `--help` | Displays usage instructions and available options. |
| `--dry-run` | Previews intended operations without executing modifications. |
| Default execution | Performs the configured workflow. |

Dry-run support allows developers to inspect planned operations before executing potentially destructive or state-changing automation.

### Engineering Benefits

* Improved consistency across the C++23 and shell-based codebase.
* Reduced formatting-related noise during pull-request reviews.
* Safer execution of development automation.
* Better maintainability of build and deployment tooling.
* More predictable developer workflows.
* Improved readability and long-term maintainability.

### Continuous Standardization

Code formatting and developer tooling improvements are treated as ongoing engineering responsibilities rather than one-time cleanup activities.

The project incorporates these practices into its broader CI/CD, testing, and cross-platform development strategy.

#### Deterministic Containerized Toolchains

Linux and Windows builds are isolated within Dockerized cross-compilation environments to ensure reproducibility and eliminate host-environment drift.

Key engineering characteristics include:

* deterministic Docker-based build environments
* isolated cross-platform toolchains
* automated artifact extraction
* parallelized native compilation
* structured logging pipelines
* failure-aware orchestration
* reproducible CI/CD execution paths

The orchestration layer separates:

* local host compilation responsibilities
* Docker-based cross-platform builds
* artifact synchronization
* runtime validation
* binary extraction workflows

This separation enables consistent multi-platform binary generation while preserving clean environmental boundaries between host and containerized toolchains.

#### Runtime Verification & Observability

The platform incorporates explicit runtime validation and observability throughout the native build lifecycle.

Engineering considerations include:

* GoogleTest integration across all targets
* structured build and execution logging
* runtime test output propagation
* failure-state visibility
* environment verification
* automated validation orchestration

During implementation, additional attention was required to expose suppressed runtime logs generated inside Docker BuildKit execution layers. This ensured native test execution output remained observable during CI/CD operations and improved debugging visibility for containerized builds.

#### Engineering Focus

The broader objective of the build pipeline is not only portability, but operational reliability and delivery-system ownership.

The project emphasizes:

* systems-level engineering
* infrastructure-aware development
* cross-platform runtime behavior
* deterministic deployment workflows
* practical DevEx tooling
* automated verification pipelines

Rather than treating native compilation as an isolated build step, the platform approaches compilation, validation, testing, orchestration, and artifact lifecycle management as a unified engineering system.

---

## Quick Start

### Prerequisites

Before running the platform locally, ensure the following dependencies are available:

* Docker & Docker Compose
* Apple Silicon (M1/M2/M3 Recommended) or ARM64/x64 Linux/Windows environments
* .NET 11 SDK (optional for local development)
* CMake and Clang/GCC toolchains (required for native builds outside Docker)

```Bash
# 1. Build and Start Containers
docker compose -f 'docker/docker-compose.yml' up -d --build

# 2. Verify Health
docker ps
# Ensure 'case-api' is Up and mapped to 0.0.0.0:8080
```

### Authentication & API Contract

The API implements JWT-based authentication using username/password credentials. The authentication service validates user credentials and issues a signed JSON Web Token (JWT), which clients must provide when accessing protected endpoints.

#### Authentication Architecture

* **Credential-Based Authentication:** Clients authenticate using a username and password through the dedicated login endpoint.
* **JWT Issuance:** The authentication service generates a signed JWT following successful credential validation.
* **Bearer Token Authorization:** Protected API endpoints require the issued JWT in the HTTP Authorization header.
* **Token Validation:** The ASP.NET Core authentication middleware validates token signatures, issuer, audience, and expiration.
* **Swagger Integration:** Swagger UI supports HTTP Bearer authentication, allowing authenticated endpoint testing directly through the API documentation interface.

#### 1. Obtain Bearer Token

Endpoint: `POST /api/Auth/login`

```bash
curl -X POST http://localhost:8080/api/Auth/login \
     -H "Content-Type: application/json" \
     -d '{"username": "admin", "password": "password"}'
```

The authentication endpoint returns a JWT access token after successful credential validation.

#### 2. Execute Conversion

Endpoint: `POST /api/WordCase/convert`

```bash
curl -X POST http://localhost:8080/api/WordCase/convert \
     -H "Authorization: Bearer <YOUR_TOKEN>" \
     -H "Content-Type: application/json" \
     -d '{"Text": "hello m2", "Choice": 1}'
```

The gateway validates the Bearer token before allowing the request to reach the managed-to-native processing pipeline.

**Security Note:** JWT signing keys and user credentials must be supplied through secure configuration rather than committed to source control. Production deployments should also enforce HTTPS and restrict CORS to trusted origins.

### Run the Load-Balanced Cluster

To support high-concurrency workloads and horizontal scalability, the platform uses NGINX as a Layer 7 reverse proxy and traffic distribution layer across multiple backend replicas.

* Dynamic Scaling: To support high-concurrency workloads and horizontal scalability, the platform uses NGINX as a Layer 7 reverse proxy and traffic distribution layer across multiple backend replicas.

* Health-Aware Routing: NGINX routes traffic exclusively to healthy .NET 11 backend instances, enabling graceful failover behavior, rolling deployments, and zero-downtime service maintenance.

* Latency Smoothing: minimizes tail-latency spikes caused by concurrent garbage collection cycles and managed runtime contention under burst traffic.

* Immutable Deployment Flow: The deployment pipeline follows a “Build Once, Promote Anywhere” strategy. Native binaries and application artifacts are generated once during CI/CD execution and promoted unchanged across Development, Staging, and Production environments to preserve runtime consistency.

* Cross-Platform Runtime Support: while preserving consistent API behavior and ABI compatibility across all supported operating systems.

[Read the Load Balancing & Orchestration Guide →](Docs/LoadBalancer/LOAD_BALANCER.md)

---

## Project Timeline and Roadmap

| Milestone          | Date            | Description                                                                                                                 |
|------------------- |-----------------|-----------------------------------------------------------------------------                                                |
| Project Inception  | April 4, 2026   | Project start: Designing the C-style ABI and C++23 Strategy patterns.                                                       |
| v1.0.0 Release     | April 20, 2026  | The Foundation: Stable Polyglot Architecture. M2 P-Core optimization and 250k request validation.                           |
| v2.0.0 Release     | April 23, 2026  | The "Millionaire" Milestone: Integrated NGINX Layer 7 Load Balancing and passed the 1M request endurance test.              |
| v2.1.0 Release     | April 25, 2026  | Industrial Hardening: Full OpenTelemetry integration, CI/CD pipeline domain-standardization, and CodeQL security alignment. |
| v2.2.0 Release     | April 30, 2026  | Achieved a 25% throughput increase (2,827 req/s) and 42% median latency reduction by implementing RAII.                     |
| v3.0.0 Release     | May 7, 2026     | Finalized 1.5M request stress test (7,067 RPS), ARM64 native releases, and automated staged deployment pipeline.            |
| v3.1.0 Release     | May 15, 2026.   | Refactored CI with structured JSON logging, Apache 2.0 Licensing, and Security-Hardened NuGet dependencies.                 |
| v3.2.0 Release     | May 26, 2026    | Added ManagedSpellCheckService with runtime OS-specific binary resolution (`.dll` / `.so` / `.dylib`),                      |
| v3.3.0 Release     | May 30, 2026    | GitHub Container Registry (GHCR) publishing, automated Docker image, and release orchestration improvements.                |
| v4.0.0 Release     | May 30, 2026    | Unified Deployment Release: Full GHCR + GitHub Release synchronization, multi-stage artifact pipeline                       |

---

## Release and Versioning

This project follows Semantic Versioning (SemVer) and utilizes an automated CI/CD pipeline for artifact generation, validation, and multi-environment distribution.

* Platform-Specific Builds: Release artifacts are compiled on ARM64-native runners to optimize binary generation for Apple Silicon environments while preserving cross-platform compatibility for Linux and Windows targets.

* Immutable Deployment Strategy: The platform follows a “Build Once, Promote Anywhere” release model. Artifacts generated during the CI stage are promoted unchanged across Development, Staging, and Production environments to ensure deployment consistency and eliminate environment-specific build drift.

* Automated Release Orchestration: GitHub Actions pipelines manage build validation, integration testing, security scanning, container publishing, and staged release promotion as part of the automated delivery workflow.

* Traceability and Governance: Every production release is version-tagged and linked to a corresponding Architectural Decision Log (ADL/ADR) entry, ensuring full traceability of architectural changes, deployment history, and engineering rationale.

* Cross-Platform Artifact Distribution: The release pipeline produces platform-specific native binaries (.dll, .so, .dylib) alongside containerized deployment artifacts, enabling consistent runtime behavior across macOS, Linux, and Windows environments.

[Read the Full Release & Versioning Guide →](Docs/releases/RELEASING.md)
