
#!/usr/bin/env bash

set -Eeuo pipefail

# -----------------------------------------------------------------------------
# CONFIGURATION
# -----------------------------------------------------------------------------

readonly DOTNET_TFM="net11.0"
readonly DOTNET_CONFIGURATION="Release"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SERVICE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

API_PROJECT="$SERVICE_ROOT/src/TextOps.Api/TextOps.Api.csproj"
TEST_PROJECT="$SERVICE_ROOT/tests/TextOps.Api.Tests/TextOps.Api.Tests.csproj"
CPP_ROOT="$SERVICE_ROOT/src/Lexis.Core"

# -----------------------------------------------------------------------------
# LOGGING
# -----------------------------------------------------------------------------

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

# -----------------------------------------------------------------------------
# PREREQUISITE VALIDATION
# -----------------------------------------------------------------------------

if ! command -v dotnet >/dev/null 2>&1; then
    log_error ".NET SDK was not found."
    exit 1
fi

if ! dotnet --list-sdks | grep -q '^11\.'; then
    log_error ".NET 11 SDK is required."
    exit 1
fi

if [[ ! -f "$API_PROJECT" ]]; then
    log_error "API project not found: $API_PROJECT"
    exit 1
fi

# -----------------------------------------------------------------------------
# PLATFORM CONFIGURATION
# -----------------------------------------------------------------------------

case "$(uname -s)" in
    Darwin*)
        MATRIX_DIR="macos-dll"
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

API_BIN="$SERVICE_ROOT/src/TextOps.Api/bin/$DOTNET_CONFIGURATION/$DOTNET_TFM"
PUBLISH_DIR="$SERVICE_ROOT/artifacts/publish"

mkdir -p "$SERVICE_ROOT/artifacts"

log_info "Platform: $(uname -s)"
log_info "Native build directory: $BUILD_DIR"
log_info "Native library extension: .$LIB_EXT"

# -----------------------------------------------------------------------------
# NATIVE LIBRARY DISCOVERY
# -----------------------------------------------------------------------------

POSSIBLE_LIBRARIES=(
    "$BUILD_DIR/libLexisCore.$LIB_EXT"
    "$BUILD_DIR/$LIB_EXT/libLexisCore.$LIB_EXT"
)

if [[ "$MATRIX_DIR" == "windows-latest" ]]; then
    POSSIBLE_LIBRARIES+=(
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

    log_error "Build the native library before running this script."
    exit 1
fi

log_success "Native library found: $SRC_LIB"

# -----------------------------------------------------------------------------
# MACOS C ABI VALIDATION
# -----------------------------------------------------------------------------

if [[ "$(uname -s)" == "Darwin" ]]; then

    if ! command -v nm >/dev/null 2>&1; then
        log_error "nm is required to validate native exports."
        exit 1
    fi

    if ! nm -gU "$SRC_LIB" | grep -q '_createSpellChecker'; then
        log_error "Required C ABI export createSpellChecker is missing."
        log_error "The selected library is not the expected DLL build."
        log_error "Expected export: _createSpellChecker"
        exit 1
    fi

    log_success "C ABI export createSpellChecker verified."
fi

# -----------------------------------------------------------------------------
# RESTORE
# -----------------------------------------------------------------------------

log_info "Restoring TextOps API..."

dotnet restore "$API_PROJECT"

# -----------------------------------------------------------------------------
# BUILD
# -----------------------------------------------------------------------------

log_info "Building TextOps API ($DOTNET_CONFIGURATION)..."

dotnet build "$API_PROJECT" \
    --configuration "$DOTNET_CONFIGURATION" \
    --framework "$DOTNET_TFM" \
    --no-restore

# -----------------------------------------------------------------------------
# MANAGED TESTS
# -----------------------------------------------------------------------------

if [[ -f "$TEST_PROJECT" ]]; then

    log_info "Running TextOps API tests..."

    dotnet test "$TEST_PROJECT" \
        --configuration "$DOTNET_CONFIGURATION" \
        --framework "$DOTNET_TFM"
else
    log_warn "Managed test project not found. Skipping tests."
fi

# -----------------------------------------------------------------------------
# NATIVE LIBRARY SYNCHRONIZATION
# -----------------------------------------------------------------------------

mkdir -p "$API_BIN"

log_info "Synchronizing native library with API output..."

cp -f "$SRC_LIB" "$API_BIN/libLexisCore.$LIB_EXT"
cp -f "$SRC_LIB" "$API_BIN/LexisCore.$LIB_EXT"

log_success "Native LexisCore synchronized to API output."

# -----------------------------------------------------------------------------
# PUBLISH
# -----------------------------------------------------------------------------

log_info "Publishing TextOps API..."

rm -rf "$PUBLISH_DIR"

dotnet publish "$API_PROJECT" \
    --configuration "$DOTNET_CONFIGURATION" \
    --framework "$DOTNET_TFM" \
    --no-build \
    --output "$PUBLISH_DIR"

# Ensure the published application contains the same verified native library.
cp -f "$SRC_LIB" "$PUBLISH_DIR/libLexisCore.$LIB_EXT"

log_success "TextOps artifacts published: $PUBLISH_DIR"

# -----------------------------------------------------------------------------
# POST-PUBLISH VALIDATION
# -----------------------------------------------------------------------------

if [[ "$(uname -s)" == "Darwin" ]]; then

    PUBLISHED_LIB="$PUBLISH_DIR/libLexisCore.$LIB_EXT"
    API_OUTPUT_LIB="$API_BIN/libLexisCore.$LIB_EXT"

    if [[ ! -f "$PUBLISHED_LIB" ]]; then
        log_error "Published native library is missing."
        exit 1
    fi

    if ! nm -gU "$PUBLISHED_LIB" | grep -q '_createSpellChecker'; then
        log_error "Published native library is missing createSpellChecker."
        exit 1
    fi

    if ! nm -gU "$API_OUTPUT_LIB" | grep -q '_createSpellChecker'; then
        log_error "API output native library is missing createSpellChecker."
        exit 1
    fi

    log_success "API output C ABI validation passed."
    log_success "Published C ABI validation passed."
fi

# -----------------------------------------------------------------------------
# START API
# -----------------------------------------------------------------------------

export ASPNETCORE_ENVIRONMENT=Development
export ASPNETCORE_URLS="${ASPNETCORE_URLS:-http://0.0.0.0:5001}"

log_info "Starting TextOps API at $ASPNETCORE_URLS"

dotnet run \
    --project "$API_PROJECT" \
    --configuration "$DOTNET_CONFIGURATION" \
    --no-build
