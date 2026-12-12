
#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
#*********************************************************************/
# SYSTEM      : CaseConversionAPI Infrastructure
# SUBSYSTEM   : Managed API Runtime Layer (.NET 11)
# COMPONENT   : orchestrate-service
# VERSION     : 2.0
#
# DESCRIPTION : Orchestrates the complete lifecycle of the managed
#               API gateway, including dependency restoration,
#               compilation, native runtime synchronization,
#               publication, and local execution.
#
# FEATURES    :
#               * Automated dependency restoration
#               * Release-mode compilation
#               * Native library synchronization
#               * Platform detection
#               * Publish artifact generation
#               * .NET 11 runtime validation
#               * Local API hosting and execution
#
#*********************************************************************/

set -euo pipefail

#*********************************************************************/
# Logging Utilities
#*********************************************************************/

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

timestamp() { date +"%Y-%m-%d %H:%M:%S"; }

log_info() {
    echo -e "${BLUE}[$(timestamp)] [INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[$(timestamp)] [WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[$(timestamp)] [ERROR]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[$(timestamp)] [SUCCESS]${NC} $1"
}

#*********************************************************************/
# 1. Runtime Validation
#*********************************************************************/

log_info "Validating .NET 11 runtime..."

if ! dotnet --list-runtimes | grep -q "Microsoft.AspNetCore.App 11\."; then
    log_error ".NET 11 ASP.NET Core runtime is not installed."
    exit 1
fi

if ! dotnet --list-runtimes | grep -q "Microsoft.NETCore.App 11\."; then
    log_error ".NET 11 runtime is not installed."
    exit 1
fi

log_success ".NET 11 runtime detected."

#*********************************************************************/
# 2. Port Cleanup
#*********************************************************************/

log_info "Clearing Port 5000..."

lsof -ti:5000 | xargs kill -9 2>/dev/null || true

#*********************************************************************/
# 3. Path Synchronization
#*********************************************************************/

SCRIPT_DIR="$(
    cd "$(dirname "${BASH_SOURCE[0]}")" &&
    pwd
)"

cd "$SCRIPT_DIR/../DotNetAPI"

PROJECT_DIR="$(pwd)"

log_success "Context: Switched to $PROJECT_DIR"

#*********************************************************************/
# 4. .NET Lifecycle: Restore and Build
#*********************************************************************/

log_info "Restoring .NET dependencies..."

dotnet restore

log_info "Building project (Release)..."

dotnet build -c Release --no-restore

#*********************************************************************/
# 5. Native Binary Synchronization
#*********************************************************************/

log_info "Syncing Native C++ Engine..."

BIN_DIR="bin/Release/net11.0"

mkdir -p "$BIN_DIR"

LIB_EXT="so"
MATRIX_DIR="ubuntu-latest"

case "$(uname -s)" in
    Darwin*)
        LIB_EXT="dylib"
        MATRIX_DIR="macos-latest"
        ;;
    MINGW*|MSYS*|CYGWIN*)
        LIB_EXT="dll"
        MATRIX_DIR="windows-latest"
        ;;
    Linux*)
        LIB_EXT="so"
        MATRIX_DIR="ubuntu-latest"
        ;;
    *)
        log_error "Unsupported operating system: $(uname -s)"
        exit 1
        ;;
esac

POSSIBLE_PATHS=(
    "../CppLib/build/${MATRIX_DIR}/libProcessStringDLL.${LIB_EXT}"
    "../CppLib/build/libProcessStringDLL.${LIB_EXT}"
    "../CppLib/build/lib/libProcessStringDLL.${LIB_EXT}"
)

SRC_LIB=""

for path in "${POSSIBLE_PATHS[@]}"; do
    if [[ -f "$path" ]]; then
        SRC_LIB="$path"
        break
    fi
done

if [[ -z "$SRC_LIB" ]]; then
    log_error "Native library not found: libProcessStringDLL.${LIB_EXT}"
    log_error "Expected platform build directory: ${MATRIX_DIR}"
    exit 1
fi

ABS_BIN_DIR="${PROJECT_DIR}/${BIN_DIR}"

cp "$SRC_LIB" "$ABS_BIN_DIR/libProcessStringDLL.${LIB_EXT}"
cp "$SRC_LIB" "$ABS_BIN_DIR/ProcessStringDLL.${LIB_EXT}"

# Export native library search paths.

export DYLD_LIBRARY_PATH="$ABS_BIN_DIR:${DYLD_LIBRARY_PATH:-}"
export LD_LIBRARY_PATH="$ABS_BIN_DIR:${LD_LIBRARY_PATH:-}"

log_success "Native library synchronized."

file "$ABS_BIN_DIR/libProcessStringDLL.${LIB_EXT}"

#*********************************************************************/
# 6. Publish API Artifacts
#*********************************************************************/

log_info "Publishing API artifacts..."

PUBLISH_DIR="../../../publish"

mkdir -p "$PUBLISH_DIR"

dotnet publish \
    -c Release \
    -o "$PUBLISH_DIR" \
    --no-build

cp "$ABS_BIN_DIR/"*."$LIB_EXT" "$PUBLISH_DIR/"

log_success "API artifacts published to: $(cd "$PUBLISH_DIR" && pwd)"

#*********************************************************************/
# 7. Runtime Execution
#*********************************************************************/

export ASPNETCORE_ENVIRONMENT=Development

log_info "Starting .NET 11 API..."

# Run the compiled application.
# The API is not considered live until its process starts.

dotnet run \
    -c Release \
    --no-build \
    --no-launch-profile

