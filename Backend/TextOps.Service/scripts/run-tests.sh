#!/usr/bin/env bash

set -Eeuo pipefail

readonly DOTNET_CONFIGURATION="Release"
readonly DOTNET_TFM="net11.0"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SERVICE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TEST_PROJECT="$SERVICE_ROOT/tests/TextOps.Api.Tests/TextOps.Api.Tests.csproj"

RED='\033[0;31m'; GREEN='\033[0;32m'; BLUE='\033[0;34m'; NC='\033[0m'
timestamp() { date +"%Y-%m-%d %H:%M:%S"; }
log_info() { printf "${BLUE}[%s] [INFO]${NC} %s\n" "$(timestamp)" "$1"; }
log_success() { printf "${GREEN}[%s] [SUCCESS]${NC} %s\n" "$(timestamp)" "$1"; }
log_error() { printf "${RED}[%s] [ERROR]${NC} %s\n" "$(timestamp)" "$1" >&2; }

if [[ ! -f "$TEST_PROJECT" ]]; then
    log_error "Test project not found: $TEST_PROJECT"
    exit 1
fi

if ! dotnet --list-sdks | grep -q '^11\.'; then
    log_error ".NET 11 SDK is required."
    exit 1
fi

log_info "Running TextOps API tests..."
dotnet test "$TEST_PROJECT" \
    --configuration "$DOTNET_CONFIGURATION" \
    --framework "$DOTNET_TFM"

log_success "TextOps API tests passed."
