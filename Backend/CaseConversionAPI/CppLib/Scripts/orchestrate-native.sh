
#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
#*********************************************************************/
# SYSTEM      : CaseConversionAPI Infrastructure
# SUBSYSTEM   : Native Processing Engine
# COMPONENT   : orchestrate-native
# VERSION     : 2.0
#
# DESCRIPTION : Configures, builds, validates, and executes the native
#               C++23 conversion engine across supported platforms.
#
# FEATURES    :
#               * C++23 language standard enforcement
#               * macOS Apple Silicon ARM64 optimization
#               * Linux native compilation
#               * Windows MinGW cross-compilation / MSVC
#               * Automated clang-format integration
#               * Parallel compilation
#               * CTest / GoogleTest execution
#               * Build failure propagation
#               * Platform-aware execution validation
#               * CI/CD-friendly exit codes
#
# LOCATION    : Backend/CaseConversionAPI/CppLib/Scripts/
#               orchestrate-native.sh
#
# LICENSE     : Apache License, Version 2.0
#*********************************************************************/

set -Eeuo pipefail

#*********************************************************************/
# 1. Logging Utilities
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

die() {
    log_error "$1"
    exit 1
}

#*********************************************************************/
# 2. Argument Handling
#*********************************************************************/

if [[ "$#" -ne 1 ]]; then
    echo "Usage: $0 <matrix-os>"
    echo "Example: $0 macos-latest"
    echo "         $0 ubuntu-latest"
    echo "         $0 windows-latest"
    exit 1
fi

OS_TARGET="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')"

log_info "Targeting Matrix OS: $OS_TARGET"

#*********************************************************************/
# 3. Environment & Path Synchronization
#*********************************************************************/

log_info "Validating build environment..."

for dependency in cmake; do
    command -v "$dependency" >/dev/null 2>&1 ||
        die "$dependency is not installed."
done

SCRIPT_DIR="$(
    cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1
    pwd
)"

CPP_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

readonly BUILD_DIR="$CPP_ROOT/build/$OS_TARGET"

log_success "Workspace context: $CPP_ROOT"
log_info "Build directory: $BUILD_DIR"

mkdir -p "$BUILD_DIR"

#*********************************************************************/
# 4. Compiler & Platform Configuration
#*********************************************************************/

CMAKE_ARGS=(
    "-DCMAKE_BUILD_TYPE=Release"
    "-DCMAKE_CXX_STANDARD=23"
    "-DCMAKE_CXX_STANDARD_REQUIRED=ON"
    "-DCMAKE_CXX_EXTENSIONS=OFF"
    "-DCMAKE_EXPORT_COMPILE_COMMANDS=ON"
)

case "$OS_TARGET" in

    *macos*)
        log_info "Configuring macOS ARM64 build..."

        [[ "$(uname -s)" == "Darwin" ]] ||
            die "macOS target requires a macOS host."

        CMAKE_ARGS+=(
            "-DCMAKE_OSX_ARCHITECTURES=arm64"
            "-DARCH_ARM64=ON"
            "-DUSE_PCORES=ON"
        )
        ;;

    *ubuntu*|*linux*)
        log_info "Configuring Linux build..."

        CMAKE_ARGS+=(
            "-DCMAKE_CXX_FLAGS_RELEASE=-O3 -DNDEBUG -march=native"
            "-G"
            "Unix Makefiles"
        )
        ;;

    *windows*)
        if command -v x86_64-w64-mingw32-g++ >/dev/null 2>&1; then
            log_info "Configuring MinGW cross-compilation..."

            CMAKE_ARGS+=(
                "-G"
                "Unix Makefiles"
                "-DCMAKE_SYSTEM_NAME=Windows"
                "-DCMAKE_C_COMPILER=x86_64-w64-mingw32-gcc"
                "-DCMAKE_CXX_COMPILER=x86_64-w64-mingw32-g++"
            )
        else
            [[ "$(uname -s)" == "MINGW"* ||
               "$(uname -s)" == "MSYS"* ||
               "$(uname -s)" == "CYGWIN"* ]] ||
                die "MSVC builds must run on a Windows host."

            log_info "Configuring Visual Studio 2022..."

            CMAKE_ARGS+=(
                "-G"
                "Visual Studio 17 2022"
                "-A"
                "x64"
            )
        fi
        ;;

    *)
        die "Unsupported matrix target: $OS_TARGET"
        ;;
esac

#*********************************************************************/
# 5. Parallel Build Configuration
#*********************************************************************/

if [[ "$OS_TARGET" == *"macos"* ]]; then
    NUM_CORES="$(
        sysctl -n hw.perflevel0.logicalcpu 2>/dev/null ||
        sysctl -n hw.ncpu 2>/dev/null ||
        echo 2
    )"
else
    NUM_CORES="$(nproc 2>/dev/null || echo 2)"
fi

if ! [[ "$NUM_CORES" =~ ^[1-9][0-9]*$ ]]; then
    NUM_CORES=2
fi

log_info "Detected compilation workers: $NUM_CORES"

#*********************************************************************/
# 6. CMake Configuration
#*********************************************************************/

log_info "===== Configuring C++23 Native Engine ====="

cmake -S "$CPP_ROOT" \
      -B "$BUILD_DIR" \
      "${CMAKE_ARGS[@]}"

log_success "CMake configuration completed."

#*********************************************************************/
# 7. Source Formatting
#*********************************************************************/

log_info "Running clang-format..."

if cmake --build "$BUILD_DIR" --target format; then
    log_success "Source formatting completed."
else
    log_warn "Formatting target unavailable or failed."
fi

#*********************************************************************/
# 8. Compilation
#*********************************************************************/

log_info "===== Compiling C++23 Native Engine ====="

cmake --build "$BUILD_DIR" \
      --config Release \
      --parallel "$NUM_CORES"

log_success "C++23 compilation completed."

#*********************************************************************/
# 9. Test Execution
#*********************************************************************/

CAN_RUN=false

if [[ "$OS_TARGET" == *"macos"* &&
      "$(uname -s)" == "Darwin" ]]; then
    CAN_RUN=true
elif [[ "$OS_TARGET" == *"ubuntu"* &&
        "$(uname -s)" == "Linux" ]]; then
    CAN_RUN=true
fi

if [[ "$CAN_RUN" == true ]]; then

    log_info "===== Running GoogleTest / CTest ====="

    if ! command -v ctest >/dev/null 2>&1; then
        die "CTest is unavailable."
    fi

    ctest \
        --test-dir "$BUILD_DIR" \
        --build-config Release \
        --output-on-failure

    log_success "All registered tests passed."

else
    log_warn "Target $OS_TARGET is not native to host $(uname -s)."
    log_warn "Execution skipped. Compilation only."
fi

#*********************************************************************/
# 10. Build Completion
#*********************************************************************/

log_success "=========================================="
log_success "C++23 Native Build Workflow Completed"
log_success "Target       : $OS_TARGET"
log_success "Build        : Release"
log_success "Standard     : C++23"
log_success "Workers      : $NUM_CORES"
log_success "Build output : $BUILD_DIR"
log_success "=========================================="
