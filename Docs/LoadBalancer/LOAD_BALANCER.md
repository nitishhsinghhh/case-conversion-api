# Load Balancing and Orchestration

## 1. Scope

This document describes the NGINX front door and Docker orchestration paths
used by the Case Conversion API repository.

The implementation:

- Uses NGINX as an HTTP reverse proxy and Layer 7 load balancer.
- Uses least-connections balancing for the `backend_servers` upstream.
- Uses Docker Compose networks for internal service discovery.
- Exposes NGINX on port 80 in the load-balancer Compose file.
- Forwards application traffic to ASP.NET Core on port 8080.

## 2. Implemented Topology

```text
Client
  |
  | HTTP :80
  v
NGINX loadbalancer
  |
  | proxy_pass http://backend_servers
  v
upstream backend_servers
  |
  +-- ASP.NET Core replica(s) backend:8080
```

The frontend is a separate browser application and does not participate in
backend load balancing in the `docker-compose-load.yml` topology.

## 3. NGINX Configuration

The active configuration is [nginx.conf](../../nginx.conf).

```nginx
upstream backend_servers {
    least_conn;
    server backend:8080;
    keepalive 32;
}

server {
    listen 80;

    proxy_connect_timeout 5s;
    proxy_send_timeout 10s;
    proxy_read_timeout 10s;

    location / {
        proxy_pass http://backend_servers;
        proxy_http_version 1.1;
        proxy_set_header Connection "";
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $proxy_x_forwarded_proto;
        proxy_buffering off;
    }

    location /health {
        access_log off;
        return 200 'OK';
    }
}
```

### 3.1 Least Connections

NGINX uses `least_conn` to select the upstream that has the fewest active
connections. This is preferable to fixed round-robin when requests have
different processing durations.

Least-connections selection is only meaningful while the upstream pool contains
multiple separately routable backend instances or addresses.

### 3.2 Docker DNS

The upstream uses the Docker Compose service name `backend`, not a single
container address.

Docker DNS behavior is environment-dependent:

- Docker Compose service discovery may return one or more container addresses.
- `deploy.replicas` does not guarantee replica creation when Compose is not
  running in Swarm mode.
- Docker Compose scaling must be configured with a supported scaling command or
  expanded service definitions.
- NGINX DNS and upstream behavior should be validated with the selected Docker
  runtime.

### 3.3 Persistent Connections

`keepalive 32` creates a pool of idle upstream HTTP/1.1 connections.
`Connection ""` permits reuse for proxied requests.

Persistent connections reduce repeated TCP setup cost. They do not guarantee
equal distribution when upstream addresses are not independently represented.

### 3.4 Buffering and Timeouts

Response buffering is disabled to reduce latency for small text responses.

Proxy timeouts are:

| Timeout | Value |
| --- | --- |
| Connect | 5 seconds |
| Send | 10 seconds |
| Read | 10 seconds |

Large or slow native operations may exceed the read timeout and should not rely
on NGINX timeout values alone for request validation.

## 4. Forwarded Request Metadata

The proxy forwards:

- Original `Host`
- Remote address
- `X-Forwarded-For`
- `X-Forwarded-Proto`

The application may use these values to construct request metadata or logging.
Proxy-trusted-network configuration should be reviewed before enabling
client-IP-sensitive authorization or rate limiting.

## 5. Health and Readiness

### 5.1 Current NGINX Health Path

The current `/health` location is a local NGINX response:

```nginx
return 200 'OK';
```

It verifies that NGINX itself is responsive. It does not prove that:

- The ASP.NET process is running.
- The native library loaded successfully.
- The native service can execute conversions.
- A backend replica is reachable.

### 5.2 Recommended Backend Health Check

Before the ASP.NET application is used behind production orchestration, add a
real health endpoint and configure NGINX and the container runtime to verify:

- Host process readiness.
- Native library loading.
- Required native exports.
- Dictionary or configuration dependencies when applicable.
- OTLP configuration when startup telemetry is required.

The load-balancer `/health` location must not be conflated with application
readiness.

## 6. Docker Compose Load File

The load topology is defined in
[docker-compose-load.yml](../../docker/docker-compose-load.yml).

It defines:

- A `backend` service built from the repository root.
- A `loadbalancer` service using `nginx:latest`.
- An internal `app-network`.
- An external port `80` on NGINX.
- A `deploy.replicas: 4` hint.

### 6.1 Replica Configuration

`deploy.replicas: 4` is primarily a Swarm-style deployment setting.

To scale in standard Docker Compose, use the Compose-supported scaling mechanism
for the active Compose version or explicitly define a separate service.
After scaling, validate that DNS and upstream discovery expose the replicas.

Do not claim that four replicas are active solely because the `deploy.replicas`
field is present.

### 6.2 Native Per-Replica Memory

Each backend replica:

- Loads its own copy of the native library.
- Has its own native heap.
- Calls the C ABI independently.
- Must be built for the host and architecture.
- May consume 5 MiB or more per request payload and native result.

Scale based on:

- Container memory.
- Native library memory.
- CPU concurrency.
- Batch workload size.
- Request arrival rate.
- GC behavior.
- Host architecture.

The historical four-replica M2 configuration is not a universal sizing rule.

## 7. Failure Behavior

### 7.1 NGINX Behavior

Without active upstream health checks, NGINX may initially route a request to
an unavailable or overloaded backend.

Recommended production controls:

- Backend readiness endpoints.
- Container health checks.
- Active or passive upstream health checks.
- Retry policy for safe, idempotent operations.
- Connection limits.
- Request-size limits.
- Graceful shutdown handling.

Native crashes can terminate only the affected backend process. A load-balanced
topology may route subsequent requests to other replicas, but the surviving
layer must have enough healthy capacity to absorb the load.

### 7.2 Native Crash

An access violation or native heap corruption in `processStringDLL` can terminate
the complete ASP.NET backend process. NGINX cannot recover an already executing
native crash.

Load balancing reduces the impact of single-process failure only when:

- Multiple healthy replicas exist.
- Replicas are independently isolated.
- NGINX can detect and remove failed instances.
- New replicas can start quickly.

## 8. Horizontal Scaling

Horizontal scaling is suitable for this stateless conversion API because request
processing does not require cross-replica state.

Scaling constraints include:

- Native library availability in each image.
- Correct architecture and OS.
- Shared dictionary dependencies for separate TextOps/Lexis components.
- Batch concurrency limits inside each process.
- Container CPU and memory limits.
- JWT/configuration consistency.
- OpenTelemetry endpoint accessibility.

Sticky sessions are not required for single or batch conversion requests.

## 9. Load-Balancer Comparison

| Method | Current | Behavioral use |
| --- | --- | --- |
| Round robin | Not selected | Fixed sequence; simple and predictable |
| Least connections | Selected | Routes to the upstream with fewer active connections |
| IP hash/sticky sessions | Not configured | Not required for stateless conversion |
| Layer 4 TCP | Not used | Inspects transport only |
| Layer 7 HTTP | Used | Inspects and routes HTTP requests |

## 10. Capacity Planning

Capacity testing should measure:

- Requests per second.
- Batch payload bytes.
- P50/P95/P99 latency.
- Native execution duration.
- UTF-8 marshalling duration.
- Container CPU usage.
- Native RSS and managed heap.
- GC pause and allocation rate.
- NGINX active connections.
- Upstream failure count.
- Replica restart count.

The 5 MiB native/batch limits can create highly variable request durations.
Least-connections balancing helps, but it is not a substitute for load testing.

## 11. Security

- TLS termination may be added at NGINX or an external ingress.
- Request body size must be limited at NGINX and application boundaries.
- Trust headers only from known proxy networks.
- Expose `/health` only according to deployment policy.
- Do not log raw payload text by default.
- Keep the management and application networks separated where possible.
- Use container and host resource limits to reduce denial-of-service risk.

## 12. Known Configuration Issues

The repository should correct the following before treating the load topology as
production-ready:

1. `/health` only checks NGINX, not the ASP.NET/native stack.
2. `deploy.replicas: 4` may not create four replicas under standard Compose.
3. The load Compose file uses a build context and Dockerfile path that may not
   match the current repository layout.
4. The build context and backend service should be revalidated as namespaced paths.
5. Historical performance claims are not evidence of current C++23/.NET 11
   throughput.
6. The repository has no complete upstream active-health configuration.
7. Container resource limits vary between Compose files.

## 13. Recommended Validation

Before accepting a load-balancer configuration:

```bash
docker compose -f docker/docker-compose-load.yml config
docker compose -f docker/docker-compose-load.yml up --build
curl http://localhost/
curl http://localhost/health
docker compose -f docker/docker-compose-load.yml ps
docker compose -f docker/docker-compose-load.yml logs loadbalancer
docker compose -f docker/docker-compose-load.yml logs backend
```

Validate:

- Every backend service instance is healthy.
- NGINX resolves all intended backend addresses.
- Native DLL/SO/DYLIB architecture matches the container.
- Batch output remains ordered.
- Container restarts remain zero under normal load.
- Read, send, and connect timeouts match expected workloads.
