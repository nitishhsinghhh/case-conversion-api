
#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
#
# SYSTEM      : Case Conversion API
# COMPONENT   : Full Stack Development Launcher
# VERSION     : 1.0
#
# DESCRIPTION :
#   Starts the .NET 11 backend and Vite frontend together.
#   Automatically discovers the repository root.
#
# Backend : http://localhost:5000
# Frontend: http://127.0.0.1:5175

set -Eeuo pipefail

# ------------------------------------------------------------
# 1. Directory discovery
# ------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$SCRIPT_DIR"

while [[ ! -f "$ROOT_DIR/Backend/CaseConversionAPI/DotNetAPI/DotNetAPI.csproj" ]]; do
    PARENT_DIR="$(dirname "$ROOT_DIR")"

    if [[ "$PARENT_DIR" == "$ROOT_DIR" ]]; then
        echo "[ERROR] Repository root not found."
        exit 1
    fi

    ROOT_DIR="$PARENT_DIR"
done

API_PROJECT="$ROOT_DIR/Backend/CaseConversionAPI/DotNetAPI/DotNetAPI.csproj"
FRONTEND_DIR="${FRONTEND_DIR:-$ROOT_DIR/Frontend}"

if [[ ! -f "$API_PROJECT" ]]; then
    echo "[ERROR] API project not found: $API_PROJECT"
    exit 1
fi

if [[ ! -f "$FRONTEND_DIR/package.json" ]]; then
    echo "[ERROR] Frontend package.json not found: $FRONTEND_DIR"
    exit 1
fi

# ------------------------------------------------------------
# 2. Configuration
# ------------------------------------------------------------

API_URL="http://localhost:5000"
API_HEALTH_URL="$API_URL/swagger/v3/swagger.json"

FRONTEND_HOST="127.0.0.1"
FRONTEND_PORT=5175
FRONTEND_URL="http://${FRONTEND_HOST}:${FRONTEND_PORT}"

LOG_DIR="$ROOT_DIR/.run-logs"
mkdir -p "$LOG_DIR"

BACKEND_LOG="$LOG_DIR/backend.log"
FRONTEND_LOG="$LOG_DIR/frontend.log"

BACKEND_PID=""
FRONTEND_PID=""

# ------------------------------------------------------------
# 3. Logging
# ------------------------------------------------------------

log() {
    printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"
}

# ------------------------------------------------------------
# 4. Process management
# ------------------------------------------------------------

stop_process() {
    local pid="${1:-}"

    if [[ -z "$pid" ]]; then
        return 0
    fi

    if kill -0 "$pid" 2>/dev/null; then
        kill -TERM "$pid" 2>/dev/null || true

        for attempt in {1..10}; do
            if ! kill -0 "$pid" 2>/dev/null; then
                break
            fi
            sleep 0.5
        done

        if kill -0 "$pid" 2>/dev/null; then
            log "[WARNING] Process $pid did not stop gracefully."
            kill -KILL "$pid" 2>/dev/null || true
        fi
    fi

    wait "$pid" 2>/dev/null || true
}

cleanup() {
    local exit_code=$?

    trap - EXIT INT TERM

    echo
    log "Stopping applications launched by this script..."

    stop_process "$FRONTEND_PID"
    stop_process "$BACKEND_PID"

    log "Launcher stopped. Exit code: $exit_code"

    exit "$exit_code"
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# ------------------------------------------------------------
# 5. Prerequisite validation
# ------------------------------------------------------------

log "Repository : $ROOT_DIR"
log "API project: $API_PROJECT"
log "Frontend   : $FRONTEND_DIR"

for command_name in dotnet node npm curl lsof; do
    if ! command -v "$command_name" >/dev/null 2>&1; then
        log "[ERROR] Required command unavailable: $command_name"
        exit 1
    fi
done

log "Node version: $(node --version)"
log ".NET SDK:"
dotnet --version

# ------------------------------------------------------------
# 6. Backend startup
# ------------------------------------------------------------

log "Checking backend availability..."

if curl -fsS --max-time 5 "$API_HEALTH_URL" >/dev/null 2>&1; then

    log "[OK] Existing backend is healthy."

else

    if lsof -nP -iTCP:5000 -sTCP:LISTEN >/dev/null 2>&1; then
        log "[ERROR] Port 5000 is occupied by an unresponsive service."
        log "Inspect with:"
        log "lsof -nP -iTCP:5000 -sTCP:LISTEN"
        exit 1
    fi

    log "Starting .NET backend..."

    (
        cd "$ROOT_DIR"
        export ASPNETCORE_URLS="$API_URL"
        dotnet run \
            --project "$API_PROJECT" \
            --no-launch-profile
    ) > "$BACKEND_LOG" 2>&1 &

    BACKEND_PID=$!

    READY=false

    for attempt in {1..40}; do

        if curl -fsS --max-time 2 "$API_HEALTH_URL" >/dev/null 2>&1; then
            READY=true
            break
        fi

        if ! kill -0 "$BACKEND_PID" 2>/dev/null; then
            log "[ERROR] Backend process exited."
            tail -n 60 "$BACKEND_LOG"
            exit 1
        fi

        sleep 1
    done

    if [[ "$READY" != true ]]; then
        log "[ERROR] Backend startup timed out."
        tail -n 60 "$BACKEND_LOG"
        exit 1
    fi

    log "[OK] Backend started successfully."
fi

# ------------------------------------------------------------
# 7. Frontend dependencies
# ------------------------------------------------------------

cd "$FRONTEND_DIR"

if [[ ! -d node_modules ]]; then
    log "Installing frontend dependencies..."
    npm install
fi

VITE_BIN="$FRONTEND_DIR/node_modules/.bin/vite"

if [[ ! -x "$VITE_BIN" ]]; then
    log "Vite executable missing. Installing dependencies..."
    npm install
fi

if [[ ! -x "$VITE_BIN" ]]; then
    log "[ERROR] Vite executable not found."
    exit 1
fi

# ------------------------------------------------------------
# 8. Frontend port validation
# ------------------------------------------------------------

if lsof -nP -iTCP:"$FRONTEND_PORT" -sTCP:LISTEN >/dev/null 2>&1; then
    log "[ERROR] Port $FRONTEND_PORT is already occupied."
    log "Inspect with:"
    log "lsof -nP -iTCP:$FRONTEND_PORT -sTCP:LISTEN"
    exit 1
fi

# ------------------------------------------------------------
# 9. Start Vite frontend
# ------------------------------------------------------------

log "Starting Vite frontend..."

"$VITE_BIN" \
    --host "$FRONTEND_HOST" \
    --port "$FRONTEND_PORT" \
    --strictPort \
    --open \
    > "$FRONTEND_LOG" 2>&1 &

FRONTEND_PID=$!

READY=false

for attempt in {1..20}; do

    if curl -fsS --max-time 2 "$FRONTEND_URL/" >/dev/null 2>&1; then
        READY=true
        break
    fi

    if ! kill -0 "$FRONTEND_PID" 2>/dev/null; then
        log "[ERROR] Vite process exited."
        tail -n 60 "$FRONTEND_LOG"
        exit 1
    fi

    sleep 1
done

if [[ "$READY" != true ]]; then
    log "[ERROR] Frontend startup timed out."
    tail -n 60 "$FRONTEND_LOG"
    exit 1
fi

log "[OK] Frontend started successfully."

# ------------------------------------------------------------
# 10. Service status
# ------------------------------------------------------------

echo
echo "=================================================="
echo "       CASE CONVERSION API - FULL STACK"
echo "=================================================="
echo
echo " Backend  : $API_URL"
echo " Swagger  : $API_HEALTH_URL"
echo " Frontend : $FRONTEND_URL"
echo
echo " Backend PID : $BACKEND_PID"
echo " Frontend PID: $FRONTEND_PID"
echo
echo " Backend log : $BACKEND_LOG"
echo " Frontend log: $FRONTEND_LOG"
echo
echo " Press Ctrl+C to stop launched processes."
echo "=================================================="
echo

# ------------------------------------------------------------
# 11. Keep launcher alive
# ------------------------------------------------------------

set +e
wait "$FRONTEND_PID"
FRONTEND_EXIT_CODE=$?
set -e

log "[WARNING] Frontend exited with code $FRONTEND_EXIT_CODE."

exit "$FRONTEND_EXIT_CODE"
