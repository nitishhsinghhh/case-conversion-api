#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
#*********************************************************************/
# SYSTEM      : TextOps.Service Infrastructure
# SUBSYSTEM   : Native Processing Engine
# COMPONENT   : run-tests
# VERSION     : 1.1
#
# DESCRIPTION : Validates the .NET 11 SDK and executes the TextOps
#               API test suite using the Release configuration.
#
# FEATURES    :
#               * .NET 11 SDK and test project preflight checks
#               * Release configuration net11.0 test execution
#               * Dry-run and help support
#               * Failure-safe command execution
#
# LOCATION    : Backend/TextOps.Service/scripts/run-tests.sh
#
# REVISION HISTORY :
#               1.0 (2026-12-30) - Initial Test Runner
#               1.1 (2026-12-30) - Added Dry-Run Capability
#
# LICENSE     : Apache License, Version 2.0
#*********************************************************************/

set -Eeuo pipefail

#*********************************************************************/
# 1. Configuration
#*********************************************************************/

readonly VERSION="1.1"
readonly DOTNET_CONFIGURATION="Release"
readonly DOTNET_TFM="net11.0"

SCRIPT_DIR="$(
    cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1
    pwd
)"

readonly SERVICE_ROOT="$(
    cd "$SCRIPT_DIR/.." >/dev/null 2>&1
    pwd
)"

readonly TEST_PROJECT="$SERVICE_ROOT/tests/TextOps.Api.Tests/TextOps.Api.Tests.csproj"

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
TextOps API Test Runner

Version: $VERSION

Usage:
  ./run-tests.sh [OPTION]

Options:
  --dry-run    Display planned operations without executing tests.
  --help, -h   Display this help message.

Examples:
  ./run-tests.sh
  ./run-tests.sh --dry-run
  ./run-tests.sh --help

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
            die "Unknown argument: $arg"
            ;;
    esac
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
# 3. Preflight Validation
#*********************************************************************/

log_info "Validating test environment..."

[[ -f "$TEST_PROJECT" ]] ||
    die "Test project not found: $TEST_PROJECT"

log_success "Test project found: $TEST_PROJECT"

command -v dotnet >/dev/null 2>&1 ||
    die ".NET SDK command 'dotnet' not found."

dotnet --list-sdks | grep -q '^11\.' ||
    die ".NET 11 SDK is required."

log_success ".NET 11 SDK detected."

#*********************************************************************/
# 4. Test Execution & Completion
#*********************************************************************/

log_info "Running TextOps API tests..."

if [[ "$DRY_RUN" == true ]]; then
    log_info "Dry-run mode enabled. Test execution skipped."

    run_command dotnet test "$TEST_PROJECT" \
        --configuration "$DOTNET_CONFIGURATION" \
        --framework "$DOTNET_TFM"

    log_success "Dry-run completed. No tests were executed."
else
    dotnet test "$TEST_PROJECT" \
        --configuration "$DOTNET_CONFIGURATION" \
        --framework "$DOTNET_TFM"

    log_success "TextOps API tests passed."
fi

log_success "TextOps API Test Runner completed."