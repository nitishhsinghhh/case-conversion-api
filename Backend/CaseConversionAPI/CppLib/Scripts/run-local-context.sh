
#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
#*********************************************************************/
# SYSTEM      : CaseConversionAPI Infrastructure
# SUBSYSTEM   : Native Processing Engine
# COMPONENT   : run-local
# VERSION     : 2.0
#
# DESCRIPTION : Builds and executes the standalone native CLI using
#               the C++23 language standard on Apple Silicon.
#
# FEATURES    :
#               * C++23 compilation
#               * Apple Silicon ARM64 optimization
#               * Safe CMake configuration backup and restoration
#               * Automated clang-format integration
#               * Parallel compilation
#               * Build and execution validation
#               * Failure-safe configuration restoration
#
# LOCATION    : Backend/CaseConversionAPI/CppLib/Scripts/
#               run-local.sh
#
# LICENSE     : Apache License, Version 2.0
# AUTHOR      : Nitish Singh
#*********************************************************************/

set -Eeuo pipefail

#*********************************************************************/
# Logging Utilities
#*********************************************************************/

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

log_warn() {
    printf "${YELLOW}[%s] [WARN]${NC} %s\n" "$(timestamp)" "$1"
}

log_error() {
    printf "${RED}[%s] [ERROR]${NC} %s\n" "$(timestamp)" "$1" >&2
}

log_success() {
    printf "${GREEN}[%s] [SUCCESS]${NC} %s\n" "$(timestamp)" "$1"
}

#*********************************************************************/
# 1. Environment & Path Synchronization
#*********************************************************************/

log_info "Synchronizing workspace context..."

SCRIPT_DIR="$(
    cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1
    pwd
)"

CPP_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

readonly BUILD_DIR="$CPP_ROOT/build/macos-latest"
readonly ORIGINAL_CMAKE="$CPP_ROOT/CMakeLists.txt"
readonly LOCAL_CMAKE="$CPP_ROOT/CMakeListsLocalApp.txt"
readonly BACKUP_CMAKE="$CPP_ROOT/CMakeLists.txt.run-local.bak"

cd "$CPP_ROOT"

if [[ ! -f "$LOCAL_CMAKE" ]]; then
    log_error "Missing CMakeListsLocalApp.txt"
    exit 1
fi

if [[ ! -f "$ORIGINAL_CMAKE" ]]; then
    log_error "Missing original CMakeLists.txt"
    exit 1
fi

if [[ -e "$BACKUP_CMAKE" ]]; then
    log_error "Backup already exists. Refusing to overwrite: $BACKUP_CMAKE"
    exit 1
fi

log_success "Workspace synchronized: $CPP_ROOT"

#*********************************************************************/
# 2. Safety Backup & Context Swap
#*********************************************************************/

log_info "Switching to standalone CLI configuration..."

cp -p "$ORIGINAL_CMAKE" "$BACKUP_CMAKE"

RESTORE_REQUIRED=1

cleanup() {
    local exit_code=$?

    trap - EXIT

    if [[ "$RESTORE_REQUIRED" -eq 1 ]]; then
        if mv -f "$BACKUP_CMAKE" "$ORIGINAL_CMAKE"; then
            log_success "Original CMake configuration restored."
        else
            log_error "CRITICAL: Failed to restore original CMakeLists.txt"
            exit_code=1
        fi
    fi

    exit "$exit_code"
}

trap cleanup EXIT

cp "$LOCAL_CMAKE" "$ORIGINAL_CMAKE"

#*********************************************************************/
# 3. Build Configuration (C++23 / Apple Silicon)
#*********************************************************************/

log_info "===== Configuring C++23 CLI Application ====="

mkdir -p "$BUILD_DIR"

NUM_CORES="$(
    sysctl -n hw.perflevel0.logicalcpu 2>/dev/null ||
    sysctl -n hw.ncpu 2>/dev/null ||
    echo 2
)"

log_info "Detected compilation workers: $NUM_CORES"

cmake -S "$CPP_ROOT" -B "$BUILD_DIR" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_CXX_STANDARD=23 \
    -DCMAKE_CXX_STANDARD_REQUIRED=ON \
    -DCMAKE_CXX_EXTENSIONS=OFF \
    -DCMAKE_OSX_ARCHITECTURES=arm64 \
    -DARCH_ARM64=ON \
    -DUSE_PCORES=ON

#*********************************************************************/
# 4. Source Formatting
#*********************************************************************/

log_info "Running clang-format..."

if cmake --build "$BUILD_DIR" --target format; then
    log_success "Source formatting completed."
else
    log_warn "Formatting target failed. Continuing with compilation."
fi

#*********************************************************************/
# 5. Compilation
#*********************************************************************/

log_info "===== Compiling C++23 CLI Application ====="

cmake --build "$BUILD_DIR" \
    --config Release \
    --parallel "$NUM_CORES"

log_success "C++23 CLI compilation completed."


#*********************************************************************/
# 6. Executable Discovery & Execution
#*********************************************************************/

log_info "===== Executing CLI Application ====="

APP_BIN="$(find "$BUILD_DIR" -type f \
    \( -name "app" -o -name "app.exe" \) \
    -print -quit)"

if [[ -z "$APP_BIN" ]]; then
    log_error "CLI executable not found in $BUILD_DIR"
    exit 1
fi

if [[ ! -x "$APP_BIN" ]]; then
    log_error "CLI executable is not executable: $APP_BIN"
    exit 1
fi

log_info "Running: $APP_BIN"

"$APP_BIN"

log_success "CLI application executed successfully."

#*********************************************************************/
# 7. Workspace Restoration
#*********************************************************************/

cd "$SCRIPT_DIR"

log_info "Returned to scripts directory."
log_success "C++23 local build workflow completed."
