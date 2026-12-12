
#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
#*********************************************************************/
# SYSTEM      : CaseConversionAPI Infrastructure
# SUBSYSTEM    : Native Processing Engine
# COMPONENT   : orchestrate-native-docker
# VERSION     : 2.0
#
# DESCRIPTION : Coordinates native and containerized C++23 builds
#               to produce a unified cross-platform distribution.
#
# FEATURES    :
#               * C++23 language standard enforcement
#               * Native macOS ARM64 compilation
#               * Dockerized Linux AMD64 compilation
#               * Windows MinGW cross-compilation
#               * Dockerized GoogleTest execution
#               * Automated artifact extraction
#               * Cross-platform binary synchronization
#               * Artifact validation
#               * Failure-safe Docker cleanup
#               * Unified distribution reporting
#
# LOCATION    : Backend/CaseConversionAPI/CppLib/Scripts/
#               orchestrate-native-docker.sh
#
# LICENSE     : Apache License, Version 2.0
#*********************************************************************/

set -Eeuo pipefail

#*********************************************************************/
# 1. Configuration
#*********************************************************************/

readonly VERSION="2.0"
readonly CXX_STANDARD="23"
readonly DOCKER_IMAGE="cpp-native-cross"
readonly DOCKER_PLATFORM="linux/amd64"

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
# 2. Path Discovery
#*********************************************************************/

SCRIPT_DIR="$(
    cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1
    pwd
)"

BACKEND_ROOT="$(
    cd "$SCRIPT_DIR/../../../" >/dev/null 2>&1
    pwd
)"

REPO_ROOT="$(
    cd "$BACKEND_ROOT/.." >/dev/null 2>&1
    pwd
)"

readonly CPP_ROOT="$BACKEND_ROOT/CaseConversionAPI/CppLib"
readonly NATIVE_SCRIPT="$CPP_ROOT/Scripts/orchestrate-native.sh"
readonly DOCKERFILE_PATH="$CPP_ROOT/Scripts/Dockerfile"
readonly DIST_DIR="$CPP_ROOT/build"
readonly TEMP_EXTRACT="$DIST_DIR/docker_temp"

#*********************************************************************/
# 3. Docker State & Cleanup
#*********************************************************************/

CONTAINER_ID=""

cleanup() {
    local exit_code=$?

    trap - EXIT

    if [[ -n "$CONTAINER_ID" ]]; then
        log_info "Cleaning up temporary Docker container..."

        docker rm -f "$CONTAINER_ID" >/dev/null 2>&1 || true
        CONTAINER_ID=""
    fi

    if [[ -d "$TEMP_EXTRACT" ]]; then
        rm -rf "$TEMP_EXTRACT"
    fi

    if [[ "$exit_code" -ne 0 ]]; then
        log_error "Docker orchestration failed with exit code $exit_code."
    fi

    exit "$exit_code"
}

trap cleanup EXIT

#*********************************************************************/
# 4. Environment Validation
#*********************************************************************/

log_info "Starting C++${CXX_STANDARD} Docker orchestration v${VERSION}..."

[[ -d "$CPP_ROOT" ]] ||
    die "C++ project directory not found: $CPP_ROOT"

[[ -f "$NATIVE_SCRIPT" ]] ||
    die "Native orchestration script not found: $NATIVE_SCRIPT"

[[ -f "$DOCKERFILE_PATH" ]] ||
    die "Dockerfile not found: $DOCKERFILE_PATH"

command -v cmake >/dev/null 2>&1 ||
    die "CMake is not installed."

command -v docker >/dev/null 2>&1 ||
    die "Docker is not installed."

docker info >/dev/null 2>&1 ||
    die "Docker daemon is unavailable. Start Docker Desktop or the Docker service."

mkdir -p "$DIST_DIR"

log_success "Workspace validation completed."
log_info "Repository root: $REPO_ROOT"
log_info "C++ root: $CPP_ROOT"
log_info "Distribution: $DIST_DIR"

#*********************************************************************/
# 5. Native macOS Build
#*********************************************************************/

if [[ "$(uname -s)" == "Darwin" ]]; then

    log_info "===== STEP 1: Native macOS ARM64 Build ====="

    chmod +x "$NATIVE_SCRIPT"

    if bash "$NATIVE_SCRIPT" macos-latest; then
        log_success "macOS C++${CXX_STANDARD} build completed."
    else
        die "Native macOS build failed."
    fi

else
    log_warn "Non-macOS host detected. Native macOS build skipped."
fi

#*********************************************************************/
# 6. Docker Cross-Platform Build
#*********************************************************************/

log_info "===== STEP 2: Docker Cross-Platform Build ====="

cd "$REPO_ROOT"

log_info "Building Docker image: $DOCKER_IMAGE"
log_info "Docker platform: $DOCKER_PLATFORM"
log_info "C++ standard: C++${CXX_STANDARD}"

docker build \
    --progress=plain \
    --platform "$DOCKER_PLATFORM" \
    --build-arg "CXX_STANDARD=$CXX_STANDARD" \
    --build-arg "CMAKE_CXX_STANDARD=$CXX_STANDARD" \
    -t "$DOCKER_IMAGE" \
    -f "$DOCKERFILE_PATH" \
    .

log_success "Docker image built successfully."

#*********************************************************************/
# 7. Linux GoogleTest Validation
#*********************************************************************/

log_info "===== STEP 3: Linux GoogleTest Validation ====="

readonly LINUX_TEST_BIN="/src/Backend/CaseConversionAPI/CppLib/build/ubuntu-latest/runTests"

if docker run --rm \
    --platform "$DOCKER_PLATFORM" \
    "$DOCKER_IMAGE" \
    "$LINUX_TEST_BIN"; then

    log_success "Linux GoogleTest suite passed."

else
    die "Linux GoogleTest execution failed."
fi

#*********************************************************************/
# 8. Container Artifact Extraction
#*********************************************************************/

log_info "===== STEP 4: Extracting Build Artifacts ====="

mkdir -p "$TEMP_EXTRACT"

CONTAINER_ID="$(docker create \
    --platform "$DOCKER_PLATFORM" \
    "$DOCKER_IMAGE")"

[[ -n "$CONTAINER_ID" ]] ||
    die "Failed to create temporary Docker container."

docker cp \
    "$CONTAINER_ID:/src/Backend/CaseConversionAPI/CppLib/build/." \
    "$TEMP_EXTRACT/"

docker rm "$CONTAINER_ID" >/dev/null

CONTAINER_ID=""

log_success "Docker artifacts extracted."

#*********************************************************************/
# 9. Linux Artifact Synchronization
#*********************************************************************/

log_info "===== STEP 5: Linux Artifact Synchronization ====="

readonly LINUX_SOURCE="$TEMP_EXTRACT/ubuntu-latest/libProcessStringDLL.so"
readonly LINUX_DEST="$DIST_DIR/ubuntu-latest"

[[ -f "$LINUX_SOURCE" ]] ||
    die "Linux shared library not found: $LINUX_SOURCE"

mkdir -p "$LINUX_DEST"

cp "$LINUX_SOURCE" "$LINUX_DEST/"

log_success "Linux artifact synchronized: libProcessStringDLL.so"

#*********************************************************************/
# 10. Windows Artifact Synchronization
#*********************************************************************/

log_info "===== STEP 6: Windows Artifact Synchronization ====="

readonly WINDOWS_SOURCE="$TEMP_EXTRACT/windows-latest/libProcessStringDLL.dll"
readonly WINDOWS_DEST="$DIST_DIR/windows-latest"

[[ -f "$WINDOWS_SOURCE" ]] ||
    die "Windows DLL not found: $WINDOWS_SOURCE"

mkdir -p "$WINDOWS_DEST"

cp "$WINDOWS_SOURCE" "$WINDOWS_DEST/"

log_success "Windows artifact synchronized: libProcessStringDLL.dll"

#*********************************************************************/
# 11. macOS Artifact Validation
#*********************************************************************/

log_info "===== STEP 7: macOS Artifact Validation ====="

if [[ "$(uname -s)" == "Darwin" ]]; then

    readonly MACOS_ARTIFACT="$DIST_DIR/macos-latest/libProcessStringDLL.dylib"

    [[ -f "$MACOS_ARTIFACT" ]] ||
        die "macOS dynamic library not found: $MACOS_ARTIFACT"

    log_success "macOS artifact validated."

else
    log_warn "macOS artifact validation skipped on non-macOS host."
fi

#*********************************************************************/
# 12. Artifact Validation
#*********************************************************************/

log_info "===== STEP 8: Final Distribution Validation ====="

validate_artifact() {
    local artifact="$1"
    local description="$2"

    if [[ -f "$artifact" && -s "$artifact" ]]; then
        log_success "$description: $(du -h "$artifact" | awk '{print $1}')"
    else
        log_error "$description is missing or empty: $artifact"
        return 1
    fi
}

if [[ "$(uname -s)" == "Darwin" ]]; then
    validate_artifact \
        "$DIST_DIR/macos-latest/libProcessStringDLL.dylib" \
        "macOS ARM64 library"
fi

validate_artifact \
    "$DIST_DIR/ubuntu-latest/libProcessStringDLL.so" \
    "Linux shared library"

validate_artifact \
    "$DIST_DIR/windows-latest/libProcessStringDLL.dll" \
    "Windows dynamic library"

#*********************************************************************/
# 13. Final Distribution Report
#*********************************************************************/

echo
printf "${MAGENTA}============================================${NC}\n"
printf "${MAGENTA}       C++23 BUILD STATUS SUMMARY           ${NC}\n"
printf "${MAGENTA}============================================${NC}\n"

if [[ "$(uname -s)" == "Darwin" ]]; then
    echo "[PASS] macos-latest    (.dylib)"
else
    echo "[SKIP] macos-latest    (Non-macOS host)"
fi

echo "[PASS] ubuntu-latest   (.so)"
echo "[PASS] windows-latest  (.dll)"

printf "${MAGENTA}============================================${NC}\n"

log_success "C++${CXX_STANDARD} cross-platform build completed."
log_info "Distribution directory: $DIST_DIR"

# Docker image is retained for subsequent runs.
log_info "Docker image retained: $DOCKER_IMAGE"
