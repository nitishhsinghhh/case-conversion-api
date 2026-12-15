# ADR-044: Defer gRPC Activation until an Implementation Exists

- Status: Accepted
- Scope: `Backend/CaseConversionAPI/DotNetAPI`

## Context

The project includes a gRPC package reference and proto source location, but no
registered gRPC service or mapped gRPC endpoint was found in the active host.

## Decision

- Keep the REST API as the active external transport.
- Do not document gRPC as active until `AddGrpc`, a mapped service, generated
  contracts, and integration tests exist.
- Retain the gRPC package and proto files only when they are under active development.
- If gRPC is activated, it must use the same native service and limit/error policy
  as REST.

## Consequences

- The proto or package reference alone does not expose a network gRPC API.
- Architecture diagrams must identify REST as the implemented external transport.
