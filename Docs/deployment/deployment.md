# Deployment and Infrastructure Guide

## 1. Scope

This guide describes container build and deployment for the primary
`Backend/CaseConversionAPI` system:

- C++23 native engine.
- .NET 11 ASP.NET Core API.
- React/Vite frontend.
- Docker and Docker Compose.
- NGINX load-balancer configuration.
- Development, staging, production, and load-test Compose profiles.

`Backend/TextOps.Service` is separate but uses the repository C++23/.NET 11
baseline. It has native dictionary dependencies that require a separate
deployment process.

## 2. Deployment Architecture

```text
Browser
  |
  | HTTP
  v
Frontend container (NGINX or Vite)
  |
  | HTTP/JSON
  v
Backend container
  |
  | NativeLibrary.Load / C ABI
  v
ProcessStringDLL (.dll, .so, or .dylib)
```

For the load-balanced topology:

```text
Client -> NGINX :80 -> ASP.NET replicas :8080
                              |
                              v
                     Per-process native DLL
```

## 3. Backend Container Build

The primary backend Dockerfile is [Backend/Dockerfile](../../Backend/Dockerfile).
It uses a multi-stage build.

### 3.1 Build Stage

The build stage:

1. Uses `mcr.microsoft.com/dotnet/sdk:11.0`.
2. Installs CMake, GCC/Clang build tools, Binutils, and file utilities.
3. Copies the repository.
4. Builds `Backend/CaseConversionAPI/CppLib`.
5. Requires C++23:
   `CMAKE_CXX_STANDARD=23`.
6. Builds all CMake targets or the native library target.
7. Verifies `processStringDLL` and `freeString` exports.
8. Publishes the .NET project with `net11.0`.
9. Copies `libProcessStringDLL.so` beside `DotNetAPI.dll`.

Conceptual build flow:

```dockerfile
FROM mcr.microsoft.com/dotnet/sdk:11.0 AS build

RUN cmake \
  -S Backend/CaseConversionAPI/CppLib \
  -B Backend/CaseConversionAPI/CppLib/build \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_CXX_STANDARD=23 \
  -DCMAKE_CXX_STANDARD_REQUIRED=ON

RUN cmake --build Backend/CaseConversionAPI/CppLib/build \
  --config Release --parallel

RUN dotnet publish Backend/CaseConversionAPI/DotNetAPI \
  --configuration Release \
  --framework net11.0 \
  --output /app/publish
```

### 3.2 Native Artifact Staging

The runtime needs:

```text
/app/DotNetAPI.dll
/app/libProcessStringDLL.so
```

The Dockerfile explicitly searches CMake outputs and fails the build when the
library or exports are missing.

On Windows and macOS, native builds use `.dll` or `.dylib` artifacts instead
of the Linux `.so` artifact.

### 3.3 Runtime Stage

The runtime stage:

- Uses `mcr.microsoft.com/dotnet/aspnet:11.0`.
- Copies the published managed application.
- Copies the verified Linux native library.
- Installs libstdc++ and libgcc runtime dependencies.
- Exposes port 8080.
- Starts `DotNetAPI.dll`.

```dockerfile
FROM mcr.microsoft.com/dotnet/aspnet:11.0 AS runtime
ENV ASPNETCORE_URLS=http://+:8080
WORKDIR /app
COPY --from=build /app/publish/ .
EXPOSE 8080
ENTRYPOINT ["dotnet", "DotNetAPI.dll"]
```

## 4. Frontend Container Build

The frontend Dockerfile is [Frontend/Dockerfile](../../Frontend/Dockerfile).

Build stage:

- Node.js 20 Alpine.
- Runs `npm install`.
- Runs `npm run build`.
- Produces Vite static assets.

Runtime stage:

- NGINX stable Alpine.
- Copies the `dist` directory.
- Exposes port 80.
- Runs NGINX in the foreground.

## 5. Environment Matrix

| Environment | Backend | Frontend | Purpose |
| --- | --- | --- | --- |
| Development | Local build or Docker Compose | Vite port 5173 | Fast iteration |
| Staging | `case-api:staging` | Port 5174 or 80 | Pre-production validation |
| Production | `case-api:latest` | Port 80 | Runtime deployment |
| Load | NGINX + backend replicas | Optional | Capacity testing |

Port mapping must be verified against the active Compose file. Do not assume
every environment uses the same host port.

## 6. Development Deployment

The development template is [docker-compose.yml](../../docker/docker-compose.yml)
and [docker-compose.dev.yml](../../docker/docker-compose.dev.yml).

Start from the repository root:

```bash
docker compose -f docker/docker-compose.yml up --build
```

Development behavior:

- ASP.NET Core uses `Development`.
- The backend listens on container port 8080.
- Vite uses port 5173 in the development template.
- OTLP can target the local Jaeger service if that service is declared.
- JWT environment variables are not a substitute for secret management.

Before using Compose, verify repository-relative build contexts. Several older
Compose files refer to `../backend` while the current repository folder is
`Backend`. Update those contexts before deployment if Compose reports missing
paths.

Stop and remove the stack:

```bash
docker compose -f docker/docker-compose.yml down
```

## 7. Staging Deployment

Staging uses [docker-compose.staging.yml](../../docker/docker-compose.staging.yml).

Example:

```bash
docker build -t nitishhsinghhh/case-api:staging \
  -f Backend/Dockerfile .

docker push nitishhsinghhh/case-api:staging

docker compose -f docker/docker-compose.staging.yml pull
docker compose -f docker/docker-compose.staging.yml up -d
```

The staging file:

- Targets `linux/arm64/v8` for the backend.
- Maps host port 8081 to container port 8080.
- Uses the staging ASP.NET environment.
- Pulls the staging frontend and backend tags.
- Uses a frontend API URL pointing to host port 8081.

Staging should validate:

- Native DLL/SO loading.
- C++23 native behavior.
- .NET 11 startup.
- 5 MiB request boundaries.
- UTF-8 input and output.
- Authentication configuration.
- OpenTelemetry export.
- Frontend API routing.

## 8. Production Deployment

Production uses [docker-compose.prod.yml](../../docker/docker-compose.prod.yml).

Example:

```bash
docker build -t nitishhsinghhh/case-api:latest \
  -f Backend/Dockerfile .

docker push nitishhsinghhh/case-api:latest

docker compose -f docker/docker-compose.prod.yml pull
docker compose -f docker/docker-compose.prod.yml up -d
```

The production file:

- Uses `case-api:latest`.
- Targets `linux/arm64/v8`.
- Maps backend port 8080.
- Sets `DOTNET_gcServer=1`.
- Applies CPU and memory limits.
- Uses `always` restart policy.
- Maps frontend port 80.

Production constraints:

- Replace demo JWT credentials and hard-coded signing material.
- Use a production secret or configuration provider.
- Add explicit readiness and liveness probes.
- Pin architectures and image digests.
- Configure TLS and ingress.
- Limit public exposure of Swagger and debug features.
- Confirm that the native library architecture matches the backend image.

## 9. Load-Balanced Deployment

The load topology uses
[docker-compose-load.yml](../../docker/docker-compose-load.yml) and
[nginx.conf](../../nginx.conf).

```bash
docker compose -f docker/docker-compose-load.yml config
docker compose -f docker/docker-compose-load.yml up --build
```

NGINX listens on port 80 and sends HTTP traffic to the `backend` service on
container port 8080 using least-connections.

Important limitations:

- `deploy.replicas: 4` is a Swarm-style setting and may not scale standard
  Docker Compose installations.
- Use an appropriate scaling command or explicitly expand the service model.
- NGINX `/health` is currently a local static response.
- It does not verify the .NET API or native library.
- The Compose load file and Dockerfile context paths should be revalidated
  against the current repository layout.

## 10. Native Runtime Verification

Inside the backend container:

```bash
dotnet --info
dotnet --list-runtimes
ls -l /app/DotNetAPI.dll /app/libProcessStringDLL.so
file /app/libProcessStringDLL.so
ldd /app/libProcessStringDLL.so
nm -D /app/libProcessStringDLL.so |
  grep -E 'processStringDLL|freeString'
```

If startup fails:

1. Verify the native library name.
2. Verify architecture.
3. Verify exported symbols.
4. Verify `AppContext.BaseDirectory`.
5. Verify native runtime dependencies.
6. Review container logs.

Native loading failure is not equivalent to an ASP.NET controller error.

## 11. Application Health

Current repository status:

- NGINX exposes `/health` as a static `200 OK`.
- This endpoint verifies NGINX but not backend readiness.
- Docker Compose files do not consistently define application health checks.
- The API does not yet expose a documented native readiness endpoint.

Recommended production health endpoints:

```text
/health/live   - process is alive
/health/ready  - process, native library, and dependencies are ready
```

Readiness should verify at minimum:

- ASP.NET process responsiveness.
- Native library loaded.
- `processStringDLL` resolved.
- `freeString` resolved.
- Required configuration available.
- Required external telemetry endpoint if startup readiness depends on it.

## 12. Configuration

### 12.1 ASP.NET

Use environment variables or a secret provider:

```text
ASPNETCORE_ENVIRONMENT
ASPNETCORE_URLS
OTEL_EXPORTER_OTLP_ENDPOINT
Jwt__Issuer
Jwt__Audience
Jwt__Key
```

Do not commit or bake production signing keys into images.

### 12.2 Native Library

The native library must be:

- Built for the target OS.
- Built for the target architecture.
- Located beside the managed assembly or in an included search path.
- Paired with a compatible C ABI build.

### 12.3 Frontend

`VITE_API_URL` and API base URLs must match the externally reachable backend
address. A browser cannot access internal Docker service names unless a public
proxy exposes them.

## 13. Security

- Use HTTPS/TLS at ingress or reverse proxy.
- Remove or protect demo login credentials.
- Externalize JWT signing material.
- Do not expose NGINX management endpoints publicly.
- Limit HTTP request body size.
- Enforce native 5 MiB input validation.
- Enforce managed batch 5 MiB validation.
- Use non-root container execution where supported.
- Avoid logging raw conversion input.
- Pin and scan third-party images.
- Scan NuGet and container dependencies.

## 14. Resilience

Recommended deployment controls:

- Container restart policy.
- Readiness and liveness checks.
- Replica health checks.
- Resource requests and limits.
- Graceful process shutdown.
- Replica anti-affinity in orchestrated clusters.
- NGINX upstream health monitoring.
- OTLP collector redundancy.
- Image rollback and immutable tag or digest strategy.

Native crashes can terminate a backend process. Replication protects availability
only if remaining replicas are healthy and traffic is rerouted.

## 15. Release Promotion

A build can follow:

```text
Development build
  -> Staging image
  -> Acceptance tests
  -> Signed/immutable production image
  -> Production deployment
  -> Rollback image retained
```

Recommended image promotion:

```bash
docker pull nitishhsinghhh/case-api:<validated-tag>
docker tag nitishhsinghhh/case-api:<validated-tag> \
  nitishhsinghhh/case-api:<release-tag>
docker push nitishhsinghhh/case-api:<release-tag>
```

Avoid rebuilding the native library at every environment boundary. Rebuild only
for source or platform changes, and promote the verified artifact or image
when possible.

## 16. Validation Checklist

Before production deployment, verify:

- [ ] The image targets the intended OS and architecture.
- [ ] CMake requires C++23.
- [ ] .NET project targets net11.0.
- [ ] Native exports exist.
- [ ] Native library loads beside `DotNetAPI.dll`.
- [ ] `/api/WordCase/convert` works.
- [ ] Batch output preserves order.
- [ ] 5 MiB validation behaves consistently.
- [ ] UTF-8 input is handled correctly.
- [ ] JWT configuration is externalized.
- [ ] OTLP endpoint is reachable or safely disabled.
- [ ] Health readiness and liveness are implemented.
- [ ] Container resource limits are appropriate.
- [ ] Frontend API URL is externally reachable.
- [ ] NGINX timeout values fit native workloads.
- [ ] Logs do not expose sensitive text.
- [ ] Rollback instructions and previous image identifiers are available.

## 17. Troubleshooting

### Native library not found

Check:

- Publish output file list.
- `AppContext.BaseDirectory`.
- OS-specific library name.
- Docker build copy step.
- Architecture mismatch.
- Missing `.so` runtime dependencies.

### Native symbol not found

Check:

- Export name exactly matches `processStringDLL` or `freeString`.
- CMake uses `extern "C"`.
- Windows defines `PROCESSSTRING_EXPORTS`.
- The binary's exported symbols.

### Container exits immediately

Check:

- Missing native library.
- Invalid appsettings JSON.
- Missing configuration.
- Native load exception.
- Port binding conflict.
- Missing runtime dependencies.

### Frontend cannot reach backend

Check:

- `VITE_API_URL`.
- Browser-visible host and port.
- CORS policy.
- Container network and port mapping.
- NGINX route and upstream service name.

### Different behavior across environments

Check:

- Environment variables.
- Native architecture.
- CMake build configuration.
- Image tag/digest.
- JWT configuration.
- External OTLP availability.

## 18. Historical Performance Data

The repository contains ApacheBench and performance records from earlier builds.
Those records are historical and were collected on different runtimes,
hardware, native implementations, and container configurations.

They must not be used as a release acceptance baseline for C++23/.NET 11 until
repeated benchmarks are collected against the current artifacts and documented
with:

- Hardware.
- OS and architecture.
- Runtime versions.
- Docker image digest.
- Native build flags.
- Request payload.
- Concurrency.
- P50/P95/P99 latency.
- Failure counts.
- Repeat count.

## 19. Related Documents

- [High-level design](../Architecture/HLD.md)
- [Low-level design](../Architecture/LLD.md)
- [Memory ownership](../Architecture/MemoryOwnership.md)
- [DLL internals](../DLL_INTERNALS/README.md)
- [Load balancing](../LoadBalancer/LOAD_BALANCER.md)
- [ADR index](../adr/DECISION_LOG.md)
