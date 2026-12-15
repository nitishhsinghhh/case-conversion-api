# Architectural Decision Records

This directory contains current, focused architectural decisions. Historical decisions remain grouped below for traceability. Where a record describes a platform baseline, it applies to the component identified in that record.

## Current Decisions

| ADR | Title | Status |
| --- | --- | --- |
| [ADR-031](ADR-031-cpp23-native-engine.md) | Adopt C++23 for the native conversion engine | Accepted |
| [ADR-032](ADR-032-dotnet11-managed-layer.md) | Adopt .NET 11 for the managed conversion API | Accepted |
| [ADR-033](ADR-033-native-managed-interop.md) | Preserve the C ABI and dynamic native-library boundary | Accepted |
| [ADR-034](ADR-034-security-and-resource-limits.md) | Enforce native input and managed batch limits | Accepted |
| [ADR-035](ADR-035-build-and-quality-tooling.md) | Standardize native build and quality tooling | Accepted |
| [ADR-036](ADR-036-observability-and-deployment.md) | Standardize telemetry and container deployment | Accepted |
| [ADR-037](ADR-037-native-strategy-factory.md) | Use strategy and factory patterns for native conversions | Accepted |
| [ADR-038](ADR-038-managed-native-service-lifetime.md) | Use singleton managed ownership for the native library | Accepted |
| [ADR-039](ADR-039-rest-batch-api.md) | Expose single and batch conversion operations through REST | Accepted |
| [ADR-040](ADR-040-jwt-authentication-baseline.md) | Use JWT bearer authentication with a removable demo credential model | Accepted with security risk |
| [ADR-041](ADR-041-cross-layer-test-boundaries.md) | Test C++ and managed API behavior at separate boundaries | Accepted |
| [ADR-042](ADR-042-component-migration-separation.md) | Keep TextOps/Lexis as a separately governed migration | Accepted |
| [ADR-043](ADR-043-program-hosting-and-legacy-startup.md) | Use minimal hosting and deprecate duplicate startup configuration | Accepted |
| [ADR-044](ADR-044-grpc-readiness.md) | Defer gRPC activation until a registered implementation exists | Accepted |
| [ADR-045](ADR-045-load-balancing-and-orchestration.md) | Define load balancing and container orchestration for scalable API deployment | Accepted |

## Superseded or Component-Specific Decisions

The following decisions describe earlier platform baselines and hardware-specific experiments. They are retained for historical context and are not the current baseline unless a current ADR explicitly confirms the decision:

- P/Invoke versus gRPC for in-process native calls.
- Callee-allocates/caller-frees native memory ownership.
- Strategy, factory, dynamic loading, and UTF-8 interop choices.
- Apple M2 affinity and concurrency experiments.
- Docker, NGINX, OpenTelemetry, and environment-promotion choices.
- GoogleTest, CMake, and GitHub Actions tooling decisions.

Release-specific documents under [../releases](../releases/) remain the source of truth for the technologies used by each historical release.
