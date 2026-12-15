# ADR-036: Standardize Telemetry and Container Deployment

- Status: Accepted
- Scope: API, native engine, Docker, and CI/CD

## Context

The application spans native and managed runtimes and requires correlation across
HTTP requests, native calls, and distributed infrastructure.

## Decision

- Use OpenTelemetry and OTLP-compatible exporters for application telemetry.
- Propagate trace identifiers into native conversion calls.
- Instrument native-library loading, native conversion execution, and HTTP requests.
- Use multi-stage Docker builds for native compilation and managed publishing.
- Verify native library and managed application artifacts before starting the image.
- Expose health checks and structured startup diagnostics.

## Consequences

- Telemetry configuration is required for production diagnostics but must not expose sensitive payload content.
- Container images must contain the correct native library for the target OS and architecture.
- Health probes must match the API framework and container port.
