#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
#*********************************************************************/
# SYSTEM      : TextOps.Service Infrastructure
# SUBSYSTEM   : Native Processing Engine
# COMPONENT   : orchestrate-service
# VERSION     : 1.3
#
# DESCRIPTION : Builds, tests, publishes and runs the TextOps API
#               against the compiled LexisCore native library.
#
# FEATURES    :
#               * .NET 11 SDK and API project validation
#               * Cross-platform native library discovery
#               * macOS C ABI export verification
#               * Restore, build and managed test execution
#               * Native library synchronization with API output
#               * Publish and post-publish ABI validation
#               * Dry-run and help support
#
# LOCATION    : Backend/TextOps.Service/scripts/
#               orchestrate-service.sh
#
# LICENSE     : Apache License, Version 2.0
#*********************************************************************/

set -Eeuo pipefail

#*********************************************************************/
# 1. Configuration
#*********************************************************************/

readonly VERSION="1.3"
readonly DOTNET_TFM="net11.0"
readonly DOTNET_CONFIGURATION="Release"

SCRIPT_DIR="$(
    cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1
    pwd
)"

readonly SERVICE_ROOT="$(
    cd "$SCRIPT_DIR/.." >/dev/null 2>&1
    pwd
)"

readonly API_PROJECT="$SERVICE_ROOT/src/TextOps.Api/TextOps.Api.csproj"
readonly TEST_PROJECT="$SERVICE_ROOT/tests/TextOps.Api.Tests/TextOps.Api.Tests.csproj"
readonly CPP_ROOT="$SERVICE_ROOT/src/Lexis.Core"

readonly API_BIN="$SERVICE_ROOT/src/TextOps.Api/bin/$DOTNET_CONFIGURATION/$DOTNET_TFM"
readonly PUBLISH_DIR="$SERVICE_ROOT/artifacts/publish"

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
TextOps API Service Orchestrator

Version: $VERSION

Usage:
  ./orchestrate-service.sh [OPTION]

Options:
  --dry-run    Display planned operations without modifying files,
               building, testing, publishing or starting the API.
  --help, -h   Display this help message.

Workflow:
1. Validate prerequisites.
2. Locate the native LexisCore library.
3. Validate macOS C ABI exports.
4. Restore .NET dependencies.
5. Build TextOps API in Release configuration.
6. Run managed API tests.
7. Synchronize the native library with API output.
8. Publish the API and native library.
9. Validate published native exports.
10. Start the API.

Native build directory on macOS:
  src/Lexis.Core/build/dll

Examples:
  ./orchestrate-service.sh
  ./orchestrate-service.sh --dry-run
  ./orchestrate-service.sh --help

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

log_info "Validating prerequisites..."

command -v dotnet >/dev/null 2>&1 ||
    die ".NET SDK was not found."

SDK_LIST="$(dotnet --list-sdks)"

grep -q '^11\.' <<< "$SDK_LIST" ||
    die ".NET 11 SDK is required."

[[ -f "$API_PROJECT" ]] ||
    die "API project not found: $API_PROJECT"

command -v uname >/dev/null 2>&1 ||
    die "uname command is required."

log_success ".NET 11 SDK and API project verified."

HOST_OS="$(uname -s)"

case "$HOST_OS" in
    Darwin*)
        MATRIX_DIR="dll"
        LIB_EXT="dylib"
        LIB_NAME="libLexisCore.dylib"
        ;;
    Linux*)
        MATRIX_DIR="ubuntu-latest"
        LIB_EXT="so"
        LIB_NAME="libLexisCore.so"
        ;;
    MINGW*|MSYS*|CYGWIN*)
        MATRIX_DIR="windows-latest"
        LIB_EXT="dll"
        LIB_NAME="LexisCore.dll"
        ;;
    *)
        die "Unsupported host: $HOST_OS"
        ;;
esac

readonly BUILD_DIR="$CPP_ROOT/build/$MATRIX_DIR"

log_info "Detected platform: $HOST_OS"
log_info "Native build directory: $BUILD_DIR"
log_info "Native library: $LIB_NAME"

#*********************************************************************/
# 4. Native Library Discovery & ABI Validation
#*********************************************************************/

POSSIBLE_LIBRARIES=(
    "$BUILD_DIR/$LIB_NAME"
    "$BUILD_DIR/$LIB_EXT/$LIB_NAME"
)

if [[ "$HOST_OS" == MINGW* || "$HOST_OS" == MSYS* || "$HOST_OS" == CYGWIN* ]]; then
    POSSIBLE_LIBRARIES+=(
        "$BUILD_DIR/Release/LexisCore.dll"
        "$BUILD_DIR/Release/libLexisCore.dll"
    )
fi

SRC_LIB=""

for candidate in "${POSSIBLE_LIBRARIES[@]}"; do
    if [[ -f "$candidate" ]]; then
        SRC_LIB="$candidate"
        break
    fi
done

if [[ -z "$SRC_LIB" ]]; then
    log_error "Native LexisCore library was not found."

    for candidate in "${POSSIBLE_LIBRARIES[@]}"; do
        log_error "Checked: $candidate"
    done

    die "Build the native library before running this script."
fi

log_success "Native library found: $SRC_LIB"

validate_macos_abi() {
    local library="$1"

    command -v nm >/dev/null 2>&1 || {
        log_error "nm is required to validate native exports."
        return 1
    }

    log_info "Validating C ABI exports in: $library"

    local symbols
    symbols="$(nm -gU "$library")" || {
        log_error "Unable to inspect native library symbols."
        return 1
    }

    local required_symbols=(
        createSpellChecker
        freeSpellChecker
        checkWordABI
        freeSuggestionsBuffer
    )

    local symbol

    for symbol in "${required_symbols[@]}"; do
        if grep -Eq "[[:space:]]_?${symbol}$" <<< "$symbols"; then
            log_success "Export verified: $symbol"
        else
            log_error "Required C ABI export is missing: $symbol"
            return 1
        fi
    done

    log_success "All four native C ABI exports verified."
}

if [[ "$HOST_OS" == Darwin* ]]; then
    validate_macos_abi "$SRC_LIB"
fi

if [[ "$DRY_RUN" == true ]]; then
    log_warn "DRY-RUN mode enabled. No build, test, copy, publish or run commands will execute."
fi

#*********************************************************************/
# 5. Restore, Build & Managed Tests
#*********************************************************************/

log_info "Restoring TextOps API dependencies..."

run_command dotnet restore "$API_PROJECT"

log_info "Building TextOps API ($DOTNET_CONFIGURATION)..."

run_command dotnet build "$API_PROJECT" \
    --configuration "$DOTNET_CONFIGURATION" \
    --framework "$DOTNET_TFM" \
    --no-restore

if [[ -f "$TEST_PROJECT" ]]; then
    log_info "Restoring managed test dependencies..."

    run_command dotnet restore "$TEST_PROJECT"

    log_info "Running TextOps API tests..."

    run_command dotnet test "$TEST_PROJECT" \
        --configuration "$DOTNET_CONFIGURATION" \
        --framework "$DOTNET_TFM" \
        --no-restore
else
    log_warn "Managed test project not found. Skipping tests."
fi

#*********************************************************************/
# 6. Synchronization, Publish & Validation
#*********************************************************************/

log_info "Synchronizing native library with API output..."

run_command mkdir -p "$API_BIN"

run_command cp -f "$SRC_LIB" "$API_BIN/libLexisCore.$LIB_EXT"
run_command cp -f "$SRC_LIB" "$API_BIN/LexisCore.$LIB_EXT"

log_success "Native library synchronization completed."

log_info "Publishing TextOps API..."

run_command rm -rf "$PUBLISH_DIR"

run_command dotnet publish "$API_PROJECT" \
    --configuration "$DOTNET_CONFIGURATION" \
    --framework "$DOTNET_TFM" \
    --no-build \
    --output "$PUBLISH_DIR"

run_command cp -f "$SRC_LIB" "$PUBLISH_DIR/libLexisCore.$LIB_EXT"

log_success "Publish workflow completed: $PUBLISH_DIR"

if [[ "$HOST_OS" == Darwin* ]]; then
    readonly PUBLISHED_LIB="$PUBLISH_DIR/libLexisCore.$LIB_EXT"
    readonly API_OUTPUT_LIB="$API_BIN/libLexisCore.$LIB_EXT"

    if [[ "$DRY_RUN" == true ]]; then
        log_info "Would validate all four C ABI exports in:"
        log_info "  $API_OUTPUT_LIB"
        log_info "  $PUBLISHED_LIB"
    else
        [[ -f "$API_OUTPUT_LIB" ]] ||
            die "API output native library is missing."

        [[ -f "$PUBLISHED_LIB" ]] ||
            die "Published native library is missing."

        validate_macos_abi "$API_OUTPUT_LIB"
        validate_macos_abi "$PUBLISHED_LIB"

        log_success "API output and published C ABI validation passed."
    fi
fi

#*********************************************************************/
# 7. Start API
#*********************************************************************/

export ASPNETCORE_ENVIRONMENT=Development
export ASPNETCORE_URLS="${ASPNETCORE_URLS:-http://0.0.0.0:5001}"

log_info "API endpoint: $ASPNETCORE_URLS"

log_info "Starting TextOps API..."

run_command dotnet run \
    --project "$API_PROJECT" \
    --configuration "$DOTNET_CONFIGURATION" \
    --no-build