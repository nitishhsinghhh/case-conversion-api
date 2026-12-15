#!/usr/bin/env bash

set -Eeuo pipefail

readonly CXX_STANDARD="23"
readonly BUILD_CONFIGURATION="${BUILD_CONFIGURATION:-Release}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SERVICE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CPP_ROOT="$SERVICE_ROOT/src/Lexis.Core"
TEST_SOURCE="$SERVICE_ROOT/tests/Lexis.Core.Tests/SpellCheckerTests.cpp"

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
timestamp() { date +"%Y-%m-%d %H:%M:%S"; }
log_info() { printf "${BLUE}[%s] [INFO]${NC} %s\n" "$(timestamp)" "$1"; }
log_success() { printf "${GREEN}[%s] [SUCCESS]${NC} %s\n" "$(timestamp)" "$1"; }
log_warn() { printf "${YELLOW}[%s] [WARN]${NC} %s\n" "$(timestamp)" "$1"; }
log_error() { printf "${RED}[%s] [ERROR]${NC} %s\n" "$(timestamp)" "$1" >&2; }

for dependency in cmake c++; do
    if ! command -v "$dependency" >/dev/null 2>&1; then
        log_error "Required dependency not found: $dependency"
        exit 1
    fi
done

case "$(uname -s)" in
    Darwin*)
        MATRIX_DIR="macos-latest"
        LIB_EXT="dylib"
        ;;
    Linux*)
        MATRIX_DIR="ubuntu-latest"
        LIB_EXT="so"
        ;;
    MINGW*|MSYS*|CYGWIN*)
        MATRIX_DIR="windows-latest"
        LIB_EXT="dll"
        ;;
    *)
        log_error "Unsupported host: $(uname -s)"
        exit 1
        ;;
esac

BUILD_DIR="$CPP_ROOT/build/$MATRIX_DIR"

log_info "TextOps native orchestration"
log_info "C++ standard: C++${CXX_STANDARD}"
log_info "Configuration: ${BUILD_CONFIGURATION}"
log_info "Platform: ${MATRIX_DIR}"

if [[ ! -f "$CPP_ROOT/CMakeLists.txt" ]]; then
    log_error "CMakeLists.txt is missing."
    exit 1
fi

if [[ ! -f "$TEST_SOURCE" ]]; then
    log_error "Native test source is missing: $TEST_SOURCE"
    exit 1
fi

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

CMAKE_ARGS=(
    -S "$CPP_ROOT"
    -B "$BUILD_DIR"
    "-DCMAKE_BUILD_TYPE=$BUILD_CONFIGURATION"
    "-DCMAKE_CXX_STANDARD=$CXX_STANDARD"
    "-DCMAKE_CXX_STANDARD_REQUIRED=ON"
    "-DCMAKE_CXX_EXTENSIONS=OFF"
    "-DCMAKE_EXPORT_COMPILE_COMMANDS=ON"
)

if [[ "$MATRIX_DIR" == "windows-latest" ]]; then
    cmake "${CMAKE_ARGS[@]}" -A x64
else
    cmake "${CMAKE_ARGS[@]}"
fi

cmake --build "$BUILD_DIR" --config "$BUILD_CONFIGURATION" --parallel

ctest --test-dir "$BUILD_DIR" -C "$BUILD_CONFIGURATION" --output-on-failure

LIBRARY="$BUILD_DIR/libLexisCore.$LIB_EXT"
if [[ "$MATRIX_DIR" == "windows-latest" ]]; then
    LIBRARY="$BUILD_DIR/$BUILD_CONFIGURATION/libLexisCore.$LIB_EXT"
fi

if [[ ! -f "$LIBRARY" ]]; then
    if [[ "$MATRIX_DIR" == "windows-latest" ]]; then
        LIBRARY="$(find "$BUILD_DIR" -name "LexisCore.dll" -print -quit)"
    else
        LIBRARY="$(find "$BUILD_DIR" -name "libLexisCore.$LIB_EXT" -print -quit)"
    fi
fi

if [[ -z "${LIBRARY:-}" || ! -f "$LIBRARY" ]]; then
    log_error "LexisCore.$LIB_EXT artifact was not created."
    exit 1
fi

log_success "LexisCore native artifact: $LIBRARY"
