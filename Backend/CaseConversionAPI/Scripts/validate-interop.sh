#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
#*********************************************************************/
# SYSTEM      : CaseConversionAPI Infrastructure
# SUBSYSTEM    : Managed API Quality Assurance Layer
# COMPONENT   : run-tests
# VERSION     : 2.0
#
# DESCRIPTION : Orchestrates .NET 11 unit and integration test execution.
#               Synchronizes platform-specific C++23 native binaries
#               before executing managed tests.
#
# FEATURES    :
#               * Repository-relative path resolution
#               * Cross-platform native library discovery
#               * Native runtime library synchronization
#               * Runtime loader path configuration
#               * Native binary architecture inspection
#               * .NET 11 Release-mode build and test execution
#               * Explicit failure propagation
#
# USAGE       : backend/CaseConversionAPI/Scripts/run-tests.sh
#
#*********************************************************************/

set -Eeuo pipefail

#*********************************************************************/
# Configuration
#*********************************************************************/

readonly DOTNET_CONFIGURATION="Release"
readonly DOTNET_TFM="net11.0"
readonly TEST_PROJECT_RELATIVE="tests/DotNetTests/DotNetAPI.Tests.csproj"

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

log_success() {
    printf "${GREEN}[%s] [SUCCESS]${NC} %s\n" "$(timestamp)" "$1"
}

log_warn() {
    printf "${YELLOW}[%s] [WARN]${NC} %s\n" "$(timestamp)" "$1"
}

log_error() {
    printf "${RED}[%s] [ERROR]${NC} %s\n" "$(timestamp)" "$1" >&2
}

on_error() {
    local exit_code=$?
    log_error "Test orchestration failed (exit code: ${exit_code})."
    exit "$exit_code"
}

trap on_error ERR

#*********************************************************************/
# 1. Workspace Resolution
#*********************************************************************/

SCRIPT_DIR="$(
    cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1
    pwd
)"

PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
REPO_ROOT="$(cd "$PROJECT_DIR/../.." && pwd)"

cd "$PROJECT_DIR"

log_info "===== CaseConversionAPI Test Orchestration ====="
log_info "Repository : $REPO_ROOT"
log_info "Project    : $PROJECT_DIR"

#*********************************************************************/
# 2. Dependency Validation
#*********************************************************************/

log_info "Validating test dependencies..."

for dependency in dotnet uname cp; do
    if ! command -v "$dependency" >/dev/null 2>&1; then
        log_error "Required dependency not found: $dependency"
        exit 1
    fi
done

if ! dotnet --list-sdks | grep -q '^11\.'; then
    log_error ".NET 11 SDK is required."
    exit 1
fi

log_success "Required dependencies detected."
log_info "SDK: $(dotnet --version)"

#*********************************************************************/
# 3. Platform Detection
#*********************************************************************/

HOST_OS="$(uname -s)"

case "$HOST_OS" in
    Darwin*)
        LIB_EXT="dylib"
        MATRIX_DIR="macos-latest"
        ;;
    Linux*)
        LIB_EXT="so"
        MATRIX_DIR="ubuntu-latest"
        ;;
    MINGW*|MSYS*|CYGWIN*)
        LIB_EXT="dll"
        MATRIX_DIR="windows-latest"
        ;;
    *)
        log_error "Unsupported operating system: $HOST_OS"
        exit 1
        ;;
esac

log_success "Platform detected: $MATRIX_DIR"
log_info "Native library extension: .$LIB_EXT"

#*********************************************************************/
# 4. Test Project Validation
#*********************************************************************/

TEST_PROJECT="$PROJECT_DIR/$TEST_PROJECT_RELATIVE"

if [[ ! -f "$TEST_PROJECT" ]]; then
    log_error "Test project not found: $TEST_PROJECT"
    exit 1
fi

log_success "Test project found: $TEST_PROJECT_RELATIVE"

#*********************************************************************/
# 5. Native Library Discovery
#*********************************************************************/

log_info "===== Discovering Native C++23 Library ====="

MATRIX_SRC_LIB="$PROJECT_DIR/CppLib/build/$MATRIX_DIR/libProcessStringDLL.$LIB_EXT"
FLAT_SRC_LIB="$PROJECT_DIR/CppLib/build/libProcessStringDLL.$LIB_EXT"

if [[ -f "$MATRIX_SRC_LIB" ]]; then
    SRC_LIB="$MATRIX_SRC_LIB"
    log_success "Matrix artifact found: $SRC_LIB"
elif [[ -f "$FLAT_SRC_LIB" ]]; then
    SRC_LIB="$FLAT_SRC_LIB"
    log_warn "Using fallback native artifact: $SRC_LIB"
else
    log_error "Native library not found."
    log_error "Checked:"
    log_error "  $MATRIX_SRC_LIB"
    log_error "  $FLAT_SRC_LIB"
    log_error "Build the native C++23 target before running managed tests."
    exit 1
fi

#*********************************************************************/
# 6. Managed Test Build
#*********************************************************************/

log_info "===== Building .NET 11 Test Project ====="

dotnet build "$TEST_PROJECT" \
    --configuration "$DOTNET_CONFIGURATION" \
    --framework "$DOTNET_TFM" \
    --verbosity minimal

TEST_BIN="$PROJECT_DIR/tests/DotNetTests/bin/$DOTNET_CONFIGURATION/$DOTNET_TFM"

if [[ ! -d "$TEST_BIN" ]]; then
    log_error "Expected test output directory was not created: $TEST_BIN"
    exit 1
fi

ABS_TEST_BIN="$(cd "$TEST_BIN" && pwd)"

log_success "Managed test build completed."

#*********************************************************************/
# 7. Native Library Synchronization
#*********************************************************************/

log_info "===== Synchronizing Native Runtime Library ====="

cp "$SRC_LIB" "$ABS_TEST_BIN/libProcessStringDLL.$LIB_EXT"
cp "$SRC_LIB" "$ABS_TEST_BIN/ProcessStringDLL.$LIB_EXT"

log_success "Native library copied into managed test output."

#*********************************************************************/
# 8. Runtime Loader Configuration
#*********************************************************************/

case "$HOST_OS" in
    Darwin*)
        export DYLD_LIBRARY_PATH="$ABS_TEST_BIN${DYLD_LIBRARY_PATH:+:$DYLD_LIBRARY_PATH}"
        ;;
    Linux*)
        export LD_LIBRARY_PATH="$ABS_TEST_BIN${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
        ;;
    MINGW*|MSYS*|CYGWIN*)
        export PATH="$ABS_TEST_BIN:$PATH"
        ;;
esac

log_success "Native runtime search path configured."

#*********************************************************************/
# 9. Native Binary Inspection
#*********************************************************************/

log_info "===== Inspecting Native Binary ====="

NATIVE_TEST_BINARY="$ABS_TEST_BIN/libProcessStringDLL.$LIB_EXT"

if [[ ! -f "$NATIVE_TEST_BINARY" ]]; then
    log_error "Synchronized native binary is missing."
    exit 1
fi

if command -v file >/dev/null 2>&1; then
    file "$NATIVE_TEST_BINARY"
else
    log_warn "'file' utility unavailable; skipping binary inspection."
fi

#*********************************************************************/
# 10. Managed Test Execution
#*********************************************************************/

log_info "===== Executing .NET 11 Test Suite ====="

dotnet test "$TEST_PROJECT" \
    --configuration "$DOTNET_CONFIGURATION" \
    --framework "$DOTNET_TFM" \
    --no-build \
    --no-restore \
    --verbosity normal

log_success ".NET 11 test suite passed."

#*********************************************************************/
# 11. Completion
#*********************************************************************/

cd "$REPO_ROOT"

log_success "=============================================="
log_success "TEST ORCHESTRATION COMPLETED"
log_success "=============================================="

log_info "Platform       : $MATRIX_DIR"
log_info "Native Library : $LIB_EXT"
log_info "Configuration  : $DOTNET_CONFIGURATION"
log_info "Target         : $DOTNET_TFM"
log_info "Test Project   : $TEST_PROJECT_RELATIVE"
log_info "Repository     : $REPO_ROOT"

log_success "All managed tests passed."