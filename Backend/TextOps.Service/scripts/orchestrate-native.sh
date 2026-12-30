#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
#*********************************************************************/
# SYSTEM      : TextOps.Service Infrastructure
# SUBSYSTEM   : Native Processing Engine
# COMPONENT   : orchestrate-native
# VERSION     : 1.2
#
# DESCRIPTION : Orchestrates native C++23 configuration, compilation
#               and testing of the LexisCore shared library on the
#               detected host platform.
#
# FEATURES    :
#               * C++23 language standard enforcement
#               * Automatic host platform detection
#               * Native macOS ARM64 compilation
#               * Native Linux compilation
#               * Windows MinGW/MSYS/Cygwin host support
#               * Optional Nuspell and ICU integration
#               * CMake configuration and parallel compilation
#               * GoogleTest / CTest execution
#               * Native shared library discovery
#               * Dry-run and help support
#               * Failure-safe command execution
#
# LOCATION    : Backend/TextOps.Service/scripts/
#               orchestrate-native.sh
#
# LICENSE     : Apache License, Version 2.0
#*********************************************************************/

set -Eeuo pipefail

#*********************************************************************/
# 1. Configuration
#*********************************************************************/

readonly CXX_STANDARD="23"
readonly BUILD_CONFIGURATION="${BUILD_CONFIGURATION:-Release}"
readonly LEXIS_USE_NUSPELL="${LEXIS_USE_NUSPELL:-ON}"
readonly LEXIS_BUILD_TESTS="ON"

SCRIPT_DIR="$(
    cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1
    pwd
)"

SERVICE_ROOT="$(
    cd "$SCRIPT_DIR/.." >/dev/null 2>&1
    pwd
)"

readonly CPP_ROOT="$SERVICE_ROOT/src/Lexis.Core"
readonly TEST_SOURCE="$SERVICE_ROOT/tests/Lexis.Core.Tests/SpellCheckerTests.cpp"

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
TextOps Native Build Orchestrator

Usage:
  ./orchestrate-native.sh [OPTION]

Options:
  --dry-run    Display planned commands without executing them.
  --help, -h   Display this help message.

Environment variables:
  BUILD_CONFIGURATION
      Build configuration. Default: Release

  LEXIS_USE_NUSPELL
      Enable or disable Nuspell/ICU dictionary integration.
      Default: ON

Workflow:
1. Validate build dependencies.
2. Detect host platform.
3. Validate CMake configuration and native test source.
4. Configure CMake for C++23.
5. Build LexisCore.
6. Execute CTest.
7. Locate the generated native library.

Examples:
  ./orchestrate-native.sh
  ./orchestrate-native.sh --dry-run
  BUILD_CONFIGURATION=Debug ./orchestrate-native.sh
  LEXIS_USE_NUSPELL=OFF ./orchestrate-native.sh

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
            log_error "Unknown option: $arg"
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
# 3. Prerequisite & Platform Validation
#*********************************************************************/

log_info "Validating native build prerequisites..."

for dependency in cmake c++ ctest; do
    command -v "$dependency" >/dev/null 2>&1 ||
        die "Required dependency not found: $dependency"
done

CMAKE_VERSION="$(cmake --version | head -n 1)"

log_success "CMake available: $CMAKE_VERSION"
log_success "C++ compiler: $(command -v c++)"

HOST_OS="$(uname -s)"

case "$HOST_OS" in
    Darwin*)
        PLATFORM="macos-latest"
        MATRIX_DIR="dll"
        LIB_EXT="dylib"
        LIB_NAME="libLexisCore.dylib"
        ;;
    Linux*)
        PLATFORM="ubuntu-latest"
        MATRIX_DIR="ubuntu-latest"
        LIB_EXT="so"
        LIB_NAME="libLexisCore.so"
        ;;
    MINGW*|MSYS*|CYGWIN*)
        PLATFORM="windows-latest"
        MATRIX_DIR="windows-latest"
        LIB_EXT="dll"
        LIB_NAME="LexisCore.dll"
        ;;
    *)
        die "Unsupported host: $HOST_OS"
        ;;
esac

readonly BUILD_DIR="$CPP_ROOT/build/$MATRIX_DIR"

log_info "TextOps native orchestration"
log_info "C++ standard: C++${CXX_STANDARD}"
log_info "Configuration: $BUILD_CONFIGURATION"
log_info "Platform: $PLATFORM"
log_info "Nuspell support: $LEXIS_USE_NUSPELL"
log_info "Native tests: $LEXIS_BUILD_TESTS"
log_info "Build directory: $BUILD_DIR"

[[ -f "$CPP_ROOT/CMakeLists.txt" ]] ||
    die "CMakeLists.txt is missing: $CPP_ROOT/CMakeLists.txt"

[[ -f "$TEST_SOURCE" ]] ||
    die "Native test source is missing: $TEST_SOURCE"

log_success "CMakeLists.txt and native test source verified."

#*********************************************************************/
# 4. CMake Configuration
#*********************************************************************/

CMAKE_ARGS=(
    --fresh
    -S "$CPP_ROOT"
    -B "$BUILD_DIR"
    "-DCMAKE_BUILD_TYPE=$BUILD_CONFIGURATION"
    "-DCMAKE_CXX_STANDARD=$CXX_STANDARD"
    "-DCMAKE_CXX_STANDARD_REQUIRED=ON"
    "-DCMAKE_CXX_EXTENSIONS=OFF"
    "-DCMAKE_EXPORT_COMPILE_COMMANDS=ON"
    "-DLEXIS_USE_NUSPELL=$LEXIS_USE_NUSPELL"
    "-DLEXIS_BUILD_TESTS=$LEXIS_BUILD_TESTS"
)

if [[ "$HOST_OS" == Darwin* && "$LEXIS_USE_NUSPELL" == "ON" ]]; then
    if command -v brew >/dev/null 2>&1; then
        ICU_PREFIX="$(brew --prefix icu4c 2>/dev/null || true)"
        [[ -z "$ICU_PREFIX" && -d "/opt/homebrew/opt/icu4c@79" ]] && ICU_PREFIX="/opt/homebrew/opt/icu4c@79"
        NUSPELL_PREFIX="$(brew --prefix nuspell 2>/dev/null || true)"

        PKG_PATHS=()
        if [[ -n "$ICU_PREFIX" && -d "$ICU_PREFIX" ]]; then
            log_info "Using Homebrew ICU: $ICU_PREFIX"
            for pc_dir in "$ICU_PREFIX/lib/pkgconfig" "$ICU_PREFIX/share/pkgconfig"; do
                [[ -d "$pc_dir" ]] && PKG_PATHS+=("$pc_dir")
            done
            CMAKE_ARGS+=(
                "-DICU_ROOT=$ICU_PREFIX"
                "-DICU_INCLUDE_DIR=$ICU_PREFIX/include"
                "-DICU_UC_LIBRARY=$ICU_PREFIX/lib/libicuuc.dylib"
                "-DICU_DATA_LIBRARY=$ICU_PREFIX/lib/libicudata.dylib"
            )
        fi

        if [[ -n "$NUSPELL_PREFIX" && -d "$NUSPELL_PREFIX/lib/pkgconfig" ]]; then
            PKG_PATHS+=("$NUSPELL_PREFIX/lib/pkgconfig")
        fi

        if (( ${#PKG_PATHS[@]} > 0 )); then
            joined_pkg_paths="$(printf '%s:' "${PKG_PATHS[@]}")"
            joined_pkg_paths="${joined_pkg_paths%:}"
            export PKG_CONFIG_PATH="${joined_pkg_paths}${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
        fi
    fi
fi

if [[ "$DRY_RUN" == true ]]; then
    log_warn "DRY-RUN mode enabled. No build directory will be deleted or created."
fi

log_info "Configuring native CMake project..."

run_command cmake "${CMAKE_ARGS[@]}"

#*********************************************************************/
# 5. Build & Native Tests
#*********************************************************************/

log_info "Building LexisCore ($BUILD_CONFIGURATION)..."

run_command cmake --build "$BUILD_DIR" \
    --config "$BUILD_CONFIGURATION" \
    --parallel

log_info "Running native CTest suite..."

run_command ctest \
    --test-dir "$BUILD_DIR" \
    -C "$BUILD_CONFIGURATION" \
    --output-on-failure

#*********************************************************************/
# 6. Artifact Discovery & Completion
#*********************************************************************/

log_info "Locating LexisCore native artifact..."

if [[ "$DRY_RUN" == true ]]; then
    log_info "Expected native artifact: $BUILD_DIR/$LIB_NAME"
    log_info "Artifact discovery skipped during dry-run."
    log_success "Native orchestration dry-run completed."
    exit 0
fi

LIBRARY=""

if [[ -f "$BUILD_DIR/$LIB_NAME" ]]; then
    LIBRARY="$BUILD_DIR/$LIB_NAME"
else
    LIBRARY="$(find "$BUILD_DIR" -type f \
        \( -name "$LIB_NAME" -o -name "libLexisCore.$LIB_EXT" \) \
        -print -quit)"
fi

[[ -n "$LIBRARY" && -f "$LIBRARY" ]] ||
    die "LexisCore native artifact was not created."

log_success "LexisCore native artifact: $LIBRARY"

log_success "Native configuration completed."
log_success "Native build completed."
log_success "Native tests completed."
log_success "TextOps native orchestration passed."