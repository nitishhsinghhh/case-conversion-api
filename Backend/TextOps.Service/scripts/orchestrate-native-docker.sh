#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0

#*********************************************************************/
# SYSTEM      : TextOps.Service Infrastructure
# SUBSYSTEM    : Native Processing Engine
# COMPONENT   : orchestrate-native-docker
# VERSION     : 1.0
#
# DESCRIPTION :
#   Coordinates native and containerized C++23 builds to produce
#   a unified cross-platform distribution.
#
# USAGE :
#   ./orchestrate-native-docker.sh
#       Execute the complete cross-platform build and validation.
#
#   ./orchestrate-native-docker.sh --dry-run
#       Preview build, validation and artifact operations without
#       modifying files or starting Docker containers.
#
#   ./orchestrate-native-docker.sh --help
#       Display usage instructions and supported options.
#
# ENVIRONMENT VARIABLES :
#   DOCKER_IMAGE
#       Docker image name (default: textops-native-cross).
#
#   DOCKER_PLATFORM
#       Docker target platform (default: linux/amd64).
#
#   BUILD_CONFIGURATION
#       CMake build configuration (default: Release).
#
# EXAMPLES :
#   ./orchestrate-native-docker.sh
#
#   BUILD_CONFIGURATION=Debug ./orchestrate-native-docker.sh
#
#   DOCKER_IMAGE=lexis-native:latest \
#       ./orchestrate-native-docker.sh
#
#   ./orchestrate-native-docker.sh --dry-run
#
# FEATURES :
#   * C++23 language standard enforcement
#   * Native macOS ARM64 compilation
#   * Dockerized Linux AMD64 compilation
#   * Windows MinGW-w64 cross-compilation
#   * GoogleTest / CTest validation
#   * Automated artifact extraction
#   * Cross-platform binary synchronization
#   * Native C ABI export validation
#   * Failure-safe Docker cleanup
#   * Dry-run and help support
#   * Unified distribution reporting
#
# LOCATION    : TextOps.Service/scripts/
#               orchestrate-native-docker.sh
#
# LICENSE     : Apache License, Version 2.0
#*********************************************************************/

set -Eeuo pipefail

#*********************************************************************/
# 1. Configuration
#*********************************************************************/

readonly VERSION="1.0"
readonly CXX_STANDARD="23"

readonly DOCKER_IMAGE="${DOCKER_IMAGE:-textops-native-cross}"
readonly DOCKER_PLATFORM="${DOCKER_PLATFORM:-linux/amd64}"

readonly CONTAINER_SERVICE_ROOT="/src"
readonly CONTAINER_CPP_ROOT="$CONTAINER_SERVICE_ROOT/src/Lexis.Core"

readonly BUILD_CONFIGURATION="${BUILD_CONFIGURATION:-Release}"

DRY_RUN=false
CONTAINER_ID=""

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[1;35m'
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
# 2. Help
#*********************************************************************/

show_help() {
    cat <<EOF
TextOps.Service Native Docker Orchestrator

Version: $VERSION

Usage:
  ./orchestrate-native-docker.sh [OPTION]

Options:
  --dry-run       Preview operations without building, copying,
                  deleting or starting containers.
  --help, -h      Display this help message.

Environment variables:
  DOCKER_IMAGE
      Docker image name.
      Default: textops-native-cross

  DOCKER_PLATFORM
      Docker target platform.
      Default: linux/amd64

  BUILD_CONFIGURATION
      Native build configuration.
      Default: Release

Workflow:
  1. Validate workspace and Docker environment.
  2. Build native macOS ARM64 library when running on macOS.
  3. Build Linux and Windows targets using Docker.
  4. Execute Linux CTest suite.
  5. Extract Docker build artifacts.
  6. Synchronize native libraries.
  7. Validate all available artifacts.
  8. Generate distribution summary.

Expected artifacts:
  macOS   : libLexisCore.dylib
  Linux   : libLexisCore.so
  Windows : LexisCore.dll

Examples:
  ./orchestrate-native-docker.sh
  ./orchestrate-native-docker.sh --dry-run
  ./orchestrate-native-docker.sh --help

EOF
}

#*********************************************************************/
# 3. Argument Parsing
#*********************************************************************/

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

#*********************************************************************/
# 4. Command Execution
#*********************************************************************/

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
# 5. Path Discovery
#*********************************************************************/

SCRIPT_DIR="$(
    cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1
    pwd
)"

SERVICE_ROOT="$(
    cd "$SCRIPT_DIR/.." >/dev/null 2>&1
    pwd
)"

REPO_ROOT="$SERVICE_ROOT"

readonly CPP_ROOT="$SERVICE_ROOT/src/Lexis.Core"
readonly NATIVE_SCRIPT="$SCRIPT_DIR/orchestrate-native.sh"
readonly DOCKERFILE_PATH="$SCRIPT_DIR/Dockerfile"

readonly DIST_DIR="$CPP_ROOT/build/distribution"
readonly TEMP_EXTRACT="$CPP_ROOT/build/docker_temp"

readonly CONTAINER_BUILD_DIR="$CONTAINER_CPP_ROOT/build"

#*********************************************************************/
# 6. Failure-Safe Docker Cleanup
#*********************************************************************/

cleanup() {
    local exit_code=$?

    trap - EXIT

    if [[ "$DRY_RUN" == false ]]; then

        if [[ -n "$CONTAINER_ID" ]]; then
            log_info "Removing temporary Docker container..."

            docker rm -f "$CONTAINER_ID" >/dev/null 2>&1 || true
            CONTAINER_ID=""
        fi

        if [[ -d "$TEMP_EXTRACT" ]]; then
            rm -rf "$TEMP_EXTRACT"
        fi
    fi

    if [[ "$exit_code" -ne 0 ]]; then
        log_error "Native Docker orchestration failed with exit code $exit_code."
    fi

    exit "$exit_code"
}

trap cleanup EXIT

#*********************************************************************/
# 7. Environment Validation
#*********************************************************************/

log_info "Starting TextOps C++${CXX_STANDARD} orchestration v${VERSION}..."

[[ -d "$CPP_ROOT" ]] ||
    die "Lexis.Core project directory not found: $CPP_ROOT"

[[ -f "$CPP_ROOT/CMakeLists.txt" ]] ||
    die "CMakeLists.txt not found."

[[ -f "$NATIVE_SCRIPT" ]] ||
    die "Native orchestration script not found: $NATIVE_SCRIPT"

[[ -f "$DOCKERFILE_PATH" ]] ||
    die "Dockerfile not found: $DOCKERFILE_PATH"

for dependency in cmake docker; do
    command -v "$dependency" >/dev/null 2>&1 ||
        die "$dependency is not installed."
done

if [[ "$DRY_RUN" == false ]]; then
    docker info >/dev/null 2>&1 ||
        die "Docker daemon is unavailable. Start Docker Desktop or Docker service."
else
    log_warn "Dry-run: Docker daemon availability check skipped."
fi

HOST_OS="$(uname -s)"

log_success "Workspace validation completed."

log_info "Service root: $SERVICE_ROOT"
log_info "C++ root: $CPP_ROOT"
log_info "Distribution: $DIST_DIR"
log_info "Docker image: $DOCKER_IMAGE"
log_info "Docker platform: $DOCKER_PLATFORM"

if [[ "$DRY_RUN" == true ]]; then
    log_warn "DRY-RUN mode enabled. No filesystem or Docker changes will be made."
fi

#*********************************************************************/
# 8. Native macOS ARM64 Build
#*********************************************************************/

if [[ "$HOST_OS" == "Darwin" ]]; then

    log_info "===== STEP 1: Native macOS ARM64 Build ====="

    if [[ "$DRY_RUN" == true ]]; then
        run_command bash "$NATIVE_SCRIPT" --dry-run
    else
        bash "$NATIVE_SCRIPT"
        log_success "Native macOS C++${CXX_STANDARD} build completed."
    fi

else
    log_warn "Non-macOS host detected. Native macOS build skipped."
fi

#*********************************************************************/
# 9. Docker Cross-Platform Build
#*********************************************************************/

log_info "===== STEP 2: Docker Cross-Platform Build ====="

log_info "Docker image: $DOCKER_IMAGE"
log_info "Docker platform: $DOCKER_PLATFORM"
log_info "C++ standard: C++${CXX_STANDARD}"

run_command docker build \
    --progress=plain \
    --platform "$DOCKER_PLATFORM" \
    --build-arg "CXX_STANDARD=$CXX_STANDARD" \
    --build-arg "CMAKE_CXX_STANDARD=$CXX_STANDARD" \
    --build-arg "BUILD_CONFIGURATION=$BUILD_CONFIGURATION" \
    --build-arg "SERVICE_ROOT=$CONTAINER_SERVICE_ROOT" \
    -t "$DOCKER_IMAGE" \
    -f "$DOCKERFILE_PATH" \
    "$REPO_ROOT"

log_success "Docker build stage completed."

#*********************************************************************/
# 10. Linux CTest Validation
#*********************************************************************/

log_info "===== STEP 3: Linux CTest Validation ====="

if [[ "$DRY_RUN" == true ]]; then

    run_command docker run --rm \
        --platform "$DOCKER_PLATFORM" \
        --entrypoint ctest \
        "$DOCKER_IMAGE" \
        --test-dir "$CONTAINER_BUILD_DIR/ubuntu-latest" \
        -C "$BUILD_CONFIGURATION" \
        --output-on-failure

else

    docker run --rm \
        --platform "$DOCKER_PLATFORM" \
        --entrypoint ctest \
        "$DOCKER_IMAGE" \
        --test-dir "$CONTAINER_BUILD_DIR/ubuntu-latest" \
        -C "$BUILD_CONFIGURATION" \
        --output-on-failure ||
        die "Linux CTest execution failed."

    log_success "Linux CTest suite passed."
fi

#*********************************************************************/
# 11. Container Artifact Extraction
#*********************************************************************/

log_info "===== STEP 4: Extracting Docker Artifacts ====="

if [[ "$DRY_RUN" == true ]]; then

    log_info "Would create temporary container: $DOCKER_IMAGE"

    run_command docker create \
        --platform "$DOCKER_PLATFORM" \
        "$DOCKER_IMAGE"

    log_info "Would extract: $CONTAINER_BUILD_DIR"
    log_info "Destination: $TEMP_EXTRACT"

else

    mkdir -p "$TEMP_EXTRACT"

    CONTAINER_ID="$(docker create \
        --platform "$DOCKER_PLATFORM" \
        "$DOCKER_IMAGE")"

    [[ -n "$CONTAINER_ID" ]] ||
        die "Failed to create temporary Docker container."

    docker cp \
        "$CONTAINER_ID:$CONTAINER_BUILD_DIR/." \
        "$TEMP_EXTRACT/"

    docker rm "$CONTAINER_ID" >/dev/null
    CONTAINER_ID=""

    log_success "Docker artifacts extracted."
fi

#*********************************************************************/
# 12. Linux Artifact Synchronization
#*********************************************************************/

log_info "===== STEP 5: Linux Artifact Synchronization ====="

readonly LINUX_SOURCE="$TEMP_EXTRACT/ubuntu-latest/libLexisCore.so"
readonly LINUX_DEST="$DIST_DIR/ubuntu-latest"

if [[ "$DRY_RUN" == true ]]; then

    log_info "Would synchronize Linux library:"
    log_info "  $LINUX_SOURCE"
    log_info "  $LINUX_DEST/"

else

    [[ -s "$LINUX_SOURCE" ]] ||
        die "Linux shared library not found or empty: $LINUX_SOURCE"

    mkdir -p "$LINUX_DEST"
    cp -f "$LINUX_SOURCE" "$LINUX_DEST/"

    log_success "Linux artifact synchronized."
fi

#*********************************************************************/
# 13. Windows Artifact Synchronization
#*********************************************************************/

log_info "===== STEP 6: Windows Artifact Synchronization ====="

readonly WINDOWS_SOURCE="$TEMP_EXTRACT/windows-latest/LexisCore.dll"
readonly WINDOWS_DEST="$DIST_DIR/windows-latest"

if [[ "$DRY_RUN" == true ]]; then

    log_info "Would synchronize Windows DLL:"
    log_info "  $WINDOWS_SOURCE"
    log_info "  $WINDOWS_DEST/"

else

    [[ -s "$WINDOWS_SOURCE" ]] ||
        die "Windows DLL not found or empty: $WINDOWS_SOURCE"

    mkdir -p "$WINDOWS_DEST"
    cp -f "$WINDOWS_SOURCE" "$WINDOWS_DEST/"

    log_success "Windows artifact synchronized."
fi

#*********************************************************************/
# 14. macOS Artifact Synchronization
#*********************************************************************/

log_info "===== STEP 7: macOS Artifact Synchronization ====="

if [[ "$HOST_OS" == "Darwin" ]]; then

    readonly MACOS_SOURCE="$CPP_ROOT/build/dll/libLexisCore.dylib"
    readonly MACOS_DEST="$DIST_DIR/macos-latest"

    if [[ "$DRY_RUN" == true ]]; then

        log_info "Would synchronize macOS ARM64 library:"
        log_info "  $MACOS_SOURCE"
        log_info "  $MACOS_DEST/"

    else

        [[ -s "$MACOS_SOURCE" ]] ||
            die "macOS library not found or empty: $MACOS_SOURCE"

        mkdir -p "$MACOS_DEST"
        cp -f "$MACOS_SOURCE" "$MACOS_DEST/"

        log_success "macOS ARM64 artifact synchronized."
    fi

else
    log_warn "macOS artifact synchronization skipped on non-macOS host."
fi

#*********************************************************************/
# 15. Final Artifact Validation
#*********************************************************************/

log_info "===== STEP 8: Final Distribution Validation ====="

validate_artifact() {
    local artifact="$1"
    local description="$2"

    if [[ -s "$artifact" ]]; then
        local size
        size="$(du -h "$artifact" | awk '{print $1}')"
        log_success "$description: $size"
    else
        log_error "$description is missing or empty: $artifact"
        return 1
    fi
}

if [[ "$DRY_RUN" == true ]]; then

    log_info "Artifact validation will run after extraction."
    log_info "Expected Linux: $LINUX_DEST/libLexisCore.so"
    log_info "Expected Windows: $WINDOWS_DEST/LexisCore.dll"

    if [[ "$HOST_OS" == "Darwin" ]]; then
        log_info "Expected macOS: $DIST_DIR/macos-latest/libLexisCore.dylib"
    fi

else

    validate_artifact \
        "$LINUX_DEST/libLexisCore.so" \
        "Linux shared library"

    validate_artifact \
        "$WINDOWS_DEST/LexisCore.dll" \
        "Windows dynamic library"

    if [[ "$HOST_OS" == "Darwin" ]]; then
        validate_artifact \
            "$DIST_DIR/macos-latest/libLexisCore.dylib" \
            "macOS ARM64 library"
    fi
fi

#*********************************************************************/
# 16. macOS C ABI Validation
#*********************************************************************/

if [[ "$HOST_OS" == "Darwin" && "$DRY_RUN" == false ]]; then

    log_info "===== STEP 9: macOS C ABI Validation ====="

    MACOS_ARTIFACT="$DIST_DIR/macos-latest/libLexisCore.dylib"

    REQUIRED_SYMBOLS=(
        createSpellChecker
        freeSpellChecker
        checkWordABI
        freeSuggestionsBuffer
    )

    SYMBOL_OUTPUT="$(nm -gU "$MACOS_ARTIFACT")" ||
        die "Unable to inspect macOS library symbols."

    for symbol in "${REQUIRED_SYMBOLS[@]}"; do

        if grep -Eq "[[:space:]]_?${symbol}$" <<< "$SYMBOL_OUTPUT"; then
            log_success "C ABI export verified: $symbol"
        else
            die "Missing C ABI export: $symbol"
        fi

    done

    log_success "All required macOS C ABI exports verified."
fi

#*********************************************************************/
# 17. Final Distribution Report
#*********************************************************************/

if [[ "$DRY_RUN" == true ]]; then
    log_success "Cross-platform orchestration dry-run completed."
    exit 0
fi

echo
printf "${MAGENTA}================================================${NC}\n"
printf "${MAGENTA}       TEXTOPS C++23 BUILD STATUS SUMMARY       ${NC}\n"
printf "${MAGENTA}================================================${NC}\n"

if [[ "$HOST_OS" == "Darwin" ]]; then
    echo "[PASS] macos-latest    (ARM64 .dylib)"
else
    echo "[SKIP] macos-latest    (Native macOS build not run)"
fi

echo "[PASS] ubuntu-latest   (.so)"
echo "[PASS] windows-latest  (.dll)"

printf "${MAGENTA}================================================${NC}\n"

log_success "TextOps C++${CXX_STANDARD} cross-platform orchestration completed."
log_info "Distribution directory: $DIST_DIR"
log_info "Docker image retained: $DOCKER_IMAGE"
