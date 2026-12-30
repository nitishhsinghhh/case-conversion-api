#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
#*********************************************************************/
# SYSTEM      : TextOps.Service Infrastructure
# SUBSYSTEM   : Native Processing Engine
# COMPONENT   : validate-native-interop
# VERSION     : 1.2
#
# DESCRIPTION : Builds the TextOps .NET API in Release configuration
#               and validates LexisCore macOS native library artifacts
#               and exported C ABI symbols.
#
# FEATURES    :
#               * Project structure and native directory validation
#               * Release .NET API compilation
#               * macOS libLexisCore.dylib artifact discovery
#               * Exported C ABI symbol verification via nm
#               * Dry-run and help support
#               * Failure-safe command execution
#
# LOCATION    : Backend/TextOps.Service/scripts/
#               validate-native-interop.sh
#
# LICENSE     : Apache License, Version 2.0
#*********************************************************************/

set -Eeuo pipefail

#*********************************************************************/
# 1. Configuration
#*********************************************************************/

readonly VERSION="1.2"
readonly LIB_PATTERN="libLexisCore.dylib"

SCRIPT_DIR="$(
    cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1
    pwd
)"

readonly SERVICE_ROOT="$(
    cd "$SCRIPT_DIR/.." >/dev/null 2>&1
    pwd
)"

readonly API_PROJECT="$SERVICE_ROOT/src/TextOps.Api/TextOps.Api.csproj"
readonly CPP_ROOT="$SERVICE_ROOT/src/Lexis.Core"
readonly BUILD_DIR="$CPP_ROOT/build/dll"

DRY_RUN=false

RED='\033[0;31m'
GREEN='\033[0;32m'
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
TextOps Native Interop Validator - macOS

Version: $VERSION

Usage:
  $(basename "$0") [OPTIONS]

Options:
  -n, --dry-run   Simulate operations without executing commands.
  -h, --help      Display this help message.

Description:
  Builds the TextOps API in Release configuration, locates the
  macOS LexisCore native library, and validates all required
  exported C ABI symbols.

Examples:
  ./$(basename "$0")
  ./$(basename "$0") --dry-run
  ./$(basename "$0") --help
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -n|--dry-run)
            DRY_RUN=true
            ;;
        -h|--help)
            show_help
            exit 0
            ;;
        *)
            log_error "Unknown option: $1"
            show_help
            exit 2
            ;;
    esac
    shift
done

run_command() {
    if [[ "$DRY_RUN" == true ]]; then
        printf '[DRY-RUN] '
        printf '%q ' "$@"
        printf '\n'
    else
        "$@"
    fi
}

#*********************************************************************/
# 3. Project Validation & API Build
#*********************************************************************/

if [[ "$DRY_RUN" == true ]]; then
    log_info "Dry-run mode enabled. No commands will be executed."
fi

[[ -f "$API_PROJECT" ]] ||
    die "API project not found: $API_PROJECT"

[[ -d "$CPP_ROOT" ]] ||
    die "Native project directory not found: $CPP_ROOT"

log_info "Building TextOps API in Release configuration..."

run_command dotnet build "$API_PROJECT" --configuration Release ||
    die ".NET API build failed."

log_success ".NET API build completed."

#*********************************************************************/
# 4. Artifact Discovery & ABI Validation
#*********************************************************************/

log_info "Detected platform: macos-latest"
log_info "Native build directory: $BUILD_DIR"
log_info "Searching for native artifact: $LIB_PATTERN"

if [[ "$DRY_RUN" == true ]]; then
    run_command find "$BUILD_DIR" -name "$LIB_PATTERN" -print -quit

    log_info "Dry-run: Native artifact discovery skipped."
    log_info "Dry-run: ABI export validation skipped."

    log_success "Dry-run completed. No validation commands executed."
    exit 0
fi

[[ -d "$BUILD_DIR" ]] ||
    die "Native build directory not found: $BUILD_DIR"

LIBRARY="$(find "$BUILD_DIR" -type f -name "$LIB_PATTERN" -print -quit)"

[[ -n "$LIBRARY" && -f "$LIBRARY" ]] ||
    die "LexisCore native artifact not found: $LIB_PATTERN"

log_success "Native library found: $LIBRARY"

command -v nm >/dev/null 2>&1 ||
    die "nm utility is unavailable."

log_info "Validating exported native ABI symbols..."

EXPORTS="$(nm -gU "$LIBRARY")" ||
    die "Unable to inspect native library exports."

REQUIRED_SYMBOLS=(
    createSpellChecker
    freeSpellChecker
    checkWordABI
    freeSuggestionsBuffer
)

MISSING_SYMBOLS=()

for SYMBOL in "${REQUIRED_SYMBOLS[@]}"; do
    if printf '%s\n' "$EXPORTS" | grep -Eq "[[:space:]]_?${SYMBOL}$"; then
        log_success "Export verified: $SYMBOL"
    else
        log_error "Missing ABI symbol: $SYMBOL"
        MISSING_SYMBOLS+=("$SYMBOL")
    fi
done

if [[ ${#MISSING_SYMBOLS[@]} -gt 0 ]]; then
    log_error "Native interop validation failed."

    log_error "Missing symbols:"
    for SYMBOL in "${MISSING_SYMBOLS[@]}"; do
        printf '  - %s\n' "$SYMBOL" >&2
    done

    exit 1
fi

log_success "All four native ABI symbols verified."
log_success "TextOps native interop validation passed."