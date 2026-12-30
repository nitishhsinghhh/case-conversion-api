#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
#*********************************************************************/
# SYSTEM      : TextOps.Service Infrastructure
# SUBSYSTEM   : Native Processing Engine
# COMPONENT   : run-local
# VERSION     : 1.1
#
# DESCRIPTION : Temporarily swaps CMakeLists.txt to build, test and
#               run the local LexisApp CLI application on macOS ARM64
#               without modifying the main project architecture.
#
# FEATURES    :
#               * Safe CMakeLists.txt backup and EXIT restoration
#               * Apple Silicon P-core parallel build detection
#               * GoogleTest suite execution
#               * CLI application discovery and execution
#               * Dry-run and help support
#               * Failure-safe command execution
#
# LOCATION    : Backend/TextOps.Service/scripts/run-local.sh
#
# REVISION HISTORY :
#               1.0 (2026-04-16) - Initial Swap Logic Script
#               1.1 (2026-12-30) - Added Dry-Run Capability
#
# LICENSE     : Apache License, Version 2.0
#*********************************************************************/

set -Eeuo pipefail

#*********************************************************************/
# 1. Configuration
#*********************************************************************/

readonly VERSION="1.1"

SCRIPT_DIR="$(
    cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1
    pwd
)"

readonly CPP_ROOT="$(
    cd "$SCRIPT_DIR/../src/Lexis.Core" >/dev/null 2>&1
    pwd
)"

readonly BUILD_DIR="$CPP_ROOT/build/macos-latest"

DRY_RUN=false

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

timestamp() {
    date +"%Y-%m-%d %H:%M:%S"
}

log_info() {
    printf "${BLUE}[%s] [INFO]${NC} %s\n" "$(timestamp)" "$1"
}

log_success() {
    printf "${GREEN}[%s] [SUCCESS]${NC} %s\n" "$(timestamp)" "$1"
}

log_warn() {
    printf "${YELLOW}[%s] [WARN]${NC} %s\n" "$(timestamp)" "$1"
}

log_error() {
    printf "${RED}[%s] [ERROR]${NC} %s\n" "$(timestamp)" "$1" >&2
}

die() {
    log_error "$1"
    exit 1
}

#*********************************************************************/
# 2. Help & Argument Parsing
#*********************************************************************/

show_help() {
    cat <<EOF
TextOps Local CLI App Runner (macOS Optimized)

Version: $VERSION

Usage:
  ./run-local.sh [OPTION]

Options:
  --dry-run    Simulate without modifying files or running builds.
  --help, -h   Display this help message.

Examples:
  ./run-local.sh
  ./run-local.sh --dry-run
  ./run-local.sh --help

EOF
}

for arg in "$@"; do
    case "$arg" in
        --dry-run)
            DRY_RUN=true
            ;;
        --help|-h)
            show_help
            exit 0
            ;;
        *)
            log_error "Unknown argument: $arg"
            show_help
            exit 1
            ;;
    esac
done

run_command() {
    if [[ "$DRY_RUN" == true ]]; then
        printf "${YELLOW}[DRY-RUN]${NC} "
        printf '%q ' "$@"
        printf '\n'
    else
        "$@"
    fi
}

#*********************************************************************/
# 3. Backup & Cleanup
#*********************************************************************/

cleanup() {
    local exit_code=$?

    trap - EXIT

    if [[ "$DRY_RUN" == false && -f "$CPP_ROOT/CMakeLists.txt.bak" ]]; then
        mv "$CPP_ROOT/CMakeLists.txt.bak" "$CPP_ROOT/CMakeLists.txt"
        log_success "Configuration context restored."
    fi

    if [[ "$exit_code" -ne 0 ]]; then
        log_error "Local CLI runner failed with exit code $exit_code."
    fi

    exit "$exit_code"
}

trap cleanup EXIT

#*********************************************************************/
# 4. Workspace & Context Swap
#*********************************************************************/

log_info "Synchronizing workspace context..."

[[ -f "$CPP_ROOT/CMakeListsLocalApp.txt" ]] ||
    die "Critical file missing: CMakeListsLocalApp.txt"

[[ -f "$CPP_ROOT/CMakeLists.txt" ]] ||
    die "Critical file missing: CMakeLists.txt"

cd "$CPP_ROOT"

log_success "Workspace synchronized: $CPP_ROOT"

log_info "Preparing Local App Configuration..."

[[ ! -f "$CPP_ROOT/CMakeLists.txt.bak" ]] ||
    die "Backup already exists. Refusing to overwrite it."

if [[ "$DRY_RUN" == true ]]; then
    log_info "[DRY-RUN] Would back up CMakeLists.txt"
    log_info "[DRY-RUN] Would replace CMakeLists.txt with CMakeListsLocalApp.txt"
else
    cp "$CPP_ROOT/CMakeLists.txt" "$CPP_ROOT/CMakeLists.txt.bak"
    cp "$CPP_ROOT/CMakeListsLocalApp.txt" "$CPP_ROOT/CMakeLists.txt"
fi

#*********************************************************************/
# 5. Build Phase (Apple Silicon Optimization)
#*********************************************************************/

log_info "===== Building C++23 CLI Application ====="

if [[ "$DRY_RUN" == true ]]; then
    log_info "[DRY-RUN] Would create build directory: $BUILD_DIR"
else
    mkdir -p "$BUILD_DIR"
fi

NUM_CORES="$(sysctl -n hw.perflevel0.logicalcpu 2>/dev/null || sysctl -n hw.ncpu || echo 2)"

log_info "Detected logical CPU cores: $NUM_CORES"

run_command cmake \
    -S "$CPP_ROOT" \
    -B "$BUILD_DIR" \
    -DCMAKE_BUILD_TYPE=Release \
    -DARCH_ARM64=ON \
    -DUSE_PCORES=ON \
    -DCMAKE_OSX_ARCHITECTURES=arm64

run_command cmake \
    --build "$BUILD_DIR" \
    --config Release \
    --parallel "$NUM_CORES"

if [[ "$DRY_RUN" == true ]]; then
    log_success "Dry-run build simulation completed."
else
    log_success "CLI App built successfully."
fi

#*********************************************************************/
# 6. Test Execution
#*********************************************************************/

log_info "===== Running Test Suite ====="

if [[ "$DRY_RUN" == true ]]; then
    log_info "[DRY-RUN] Would locate runLexisTests"
    log_info "[DRY-RUN] Would execute Google Test suite"
else
    TEST_BIN="$(find "$BUILD_DIR" -name "runLexisTests" -type f -print -quit)"

    if [[ -n "$TEST_BIN" ]]; then
        "$TEST_BIN" || die "Test suite failed."
        log_success "All tests passed successfully."
    else
        log_warn "Test binary 'runLexisTests' not found. Skipping tests."
    fi
fi

#*********************************************************************/
# 7. CLI Application Execution & Restoration
#*********************************************************************/

log_info "===== Running CLI App (LexisApp) ====="

if [[ "$DRY_RUN" == true ]]; then
    log_info "[DRY-RUN] Would locate LexisApp"
    log_info "[DRY-RUN] Would execute CLI application"
    log_info "[DRY-RUN] No workspace modifications were performed."
else
    APP_BIN="$(find "$BUILD_DIR" -maxdepth 2 \
        \( -name "LexisApp" -o -name "LexisApp.exe" \) \
        -type f -print -quit)"

    [[ -n "$APP_BIN" && -f "$APP_BIN" ]] ||
        die "Binary 'LexisApp' not found in $BUILD_DIR."

    cd "$(dirname "$APP_BIN")"
    "./$(basename "$APP_BIN")"
    log_success "Execution completed."

    cd "$SCRIPT_DIR"
    log_info "Returned to scripts directory."
fi

log_success "Local CLI App Runner completed."