
#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
#*********************************************************************/
# SYSTEM      : CaseConversionAPI Infrastructure
# SUBSYSTEM   : Repository Bootstrap Framework
# COMPONENT   : create_structure
# VERSION     : 2.0
#
# DESCRIPTION : Generates the foundational monorepo directory
#               hierarchy for the CaseConversionAPI platform.
#
#               Initializes native C++23 components, .NET 11 API
#               layers, test infrastructure, automation scripts,
#               and repository-level configuration assets.
#
# FEATURES    :
#               * C++23 native project scaffolding
#               * .NET 11 API workspace initialization
#               * Native/.NET interoperability structure
#               * C++ and .NET test infrastructure
#               * Docker and platform automation layout
#               * Root configuration and documentation
#               * Safe, repeatable workspace initialization
#
# SIDE EFFECTS: Creates directories and missing boilerplate files.
#               Existing source files and documentation are preserved.
#
# LICENSE     : Apache License, Version 2.0
# AUTHOR      : Nitish Singh (nitishhsinghhh)
#*********************************************************************/

set -Eeuo pipefail

#*********************************************************************/
# Configuration
#*********************************************************************/

ROOT="CaseConversionAPI"
CXX_STANDARD=23
DOTNET_FRAMEWORK="net11.0"

#*********************************************************************/
# Logging Utilities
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

log_success() {
    printf "${GREEN}[%s] [SUCCESS]${NC} %s\n" "$(timestamp)" "$1"
}

log_warn() {
    printf "${YELLOW}[%s] [WARN]${NC} %s\n" "$(timestamp)" "$1"
}

log_error() {
    printf "${RED}[%s] [ERROR]${NC} %s\n" "$(timestamp)" "$1" >&2
}

#*********************************************************************/
# Error Handling
#*********************************************************************/

on_error() {
    local exit_code=$?
    log_error "Scaffolding failed at line ${BASH_LINENO[0]} (exit ${exit_code})."
    exit "$exit_code"
}

trap on_error ERR

#*********************************************************************/
# Dependency Validation
#*********************************************************************/

check_dependency() {
    local cmd="$1"

    if ! command -v "$cmd" >/dev/null 2>&1; then
        log_error "Missing dependency: $cmd"
        exit 1
    fi
}

validate_dependencies() {
    log_info "Validating development dependencies..."

    local dependencies=(
        bash
        mkdir
        cp
        cat
        touch
        dotnet
        cmake
        git
    )

    for dependency in "${dependencies[@]}"; do
        check_dependency "$dependency"
    done

    log_success "Required dependencies detected."
}

validate_dotnet_sdk() {
    log_info "Checking .NET SDK 11..."

    if ! dotnet --list-sdks | grep -q '^11\.'; then
        log_error ".NET 11 SDK is required."
        echo "Install: https://dotnet.microsoft.com/download/dotnet/11.0"
        exit 1
    fi

    log_success ".NET 11 SDK detected."
}

validate_cmake() {
    local version
    version="$(cmake --version | head -n 1)"

    log_success "CMake detected: $version"
}

validate_compiler() {
    if command -v clang++ >/dev/null 2>&1; then
        log_success "C++ compiler: $(clang++ --version | head -n 1)"
    elif command -v g++ >/dev/null 2>&1; then
        log_success "C++ compiler: $(g++ --version | head -n 1)"
    else
        log_error "No C++ compiler found. Install Clang or GCC."
        exit 1
    fi
}

#*********************************************************************/
# Safe File Initialization
#*********************************************************************/

create_file_if_missing() {
    local file="$1"

    if [[ ! -e "$file" ]]; then
        mkdir -p "$(dirname "$file")"
        touch "$file"
        log_success "Created: $file"
    else
        log_warn "Preserving existing file: $file"
    fi
}

#*********************************************************************/
# 1. Dependency Validation
#*********************************************************************/

validate_dependencies
validate_dotnet_sdk
validate_cmake
validate_compiler

#*********************************************************************/
# 2. Root Initialization
#*********************************************************************/

log_info "===== Initializing Workspace: $ROOT ====="

mkdir -p "$ROOT"

#*********************************************************************/
# 3. Native C++23 Layer
#*********************************************************************/

log_info "Creating C++23 native engine structure..."

mkdir -p \
    "$ROOT/CppLib/include" \
    "$ROOT/CppLib/src" \
    "$ROOT/CppLib/tests" \
    "$ROOT/CppLib/Scripts" \
    "$ROOT/CppLib/build"

create_file_if_missing "$ROOT/CppLib/CMakeLists.txt"
create_file_if_missing "$ROOT/CppLib/CMakeListsLocalApp.txt"

# Native orchestration scripts
for script in \
    run-local-context.sh \
    orchestrate-native.sh \
    orchestrate-native-docker.sh
do
    create_file_if_missing "$ROOT/CppLib/Scripts/$script"
done

create_file_if_missing "$ROOT/CppLib/Scripts/Dockerfile"

#*********************************************************************/
# 4. Managed .NET 11 API Layer
#*********************************************************************/

log_info "Creating .NET 11 API structure..."

mkdir -p \
    "$ROOT/DotNetAPI/Controllers" \
    "$ROOT/DotNetAPI/Models" \
    "$ROOT/DotNetAPI/Services" \
    "$ROOT/DotNetAPI/Middleware" \
    "$ROOT/DotNetAPI/Configuration" \
    "$ROOT/DotNetAPI/Properties"

create_file_if_missing "$ROOT/DotNetAPI/DotNetAPI.csproj"
create_file_if_missing "$ROOT/DotNetAPI/Program.cs"

create_file_if_missing \
    "$ROOT/DotNetAPI/Controllers/WordCaseController.cs"

create_file_if_missing \
    "$ROOT/DotNetAPI/Controllers/AuthController.cs"

#*********************************************************************/
# 5. Interoperability Layer
#*********************************************************************/

log_info "Creating native interoperability structure..."

mkdir -p \
    "$ROOT/Interop/include" \
    "$ROOT/Interop/src" \
    "$ROOT/lib"

#*********************************************************************/
# 6. Test Infrastructure
#*********************************************************************/

log_info "Creating test infrastructure..."

mkdir -p \
    "$ROOT/tests/CppTests" \
    "$ROOT/tests/DotNetTests" \
    "$ROOT/tests/IntegrationTests"

create_file_if_missing "$ROOT/tests/README.md"

#*********************************************************************/
# 7. Infrastructure and Automation
#*********************************************************************/

log_info "Creating infrastructure directories..."

mkdir -p \
    "$ROOT/scripts" \
    "$ROOT/docker" \
    "$ROOT/.github/workflows" \
    "$ROOT/docs" \
    "$ROOT/config"

create_file_if_missing "$ROOT/.gitignore"

#*********************************************************************/
# 8. Root CMake Configuration
#*********************************************************************/

log_info "Creating root CMake configuration..."

if [[ ! -f "$ROOT/CMakeLists.txt" ]]; then
    cat > "$ROOT/CMakeLists.txt" <<EOF
cmake_minimum_required(VERSION 3.25)

project(CaseConversionAPI
    VERSION 1.0.0
    LANGUAGES CXX
)

set(CMAKE_CXX_STANDARD ${CXX_STANDARD})
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

add_subdirectory(CppLib)
EOF
    log_success "Created root CMakeLists.txt"
else
    log_warn "Preserving existing root CMakeLists.txt"
fi

#*********************************************************************/
# 9. .NET 11 Project Configuration
#*********************************************************************/

if [[ ! -s "$ROOT/DotNetAPI/DotNetAPI.csproj" ]]; then
    cat > "$ROOT/DotNetAPI/DotNetAPI.csproj" <<EOF
<Project Sdk="Microsoft.NET.Sdk.Web">

  <PropertyGroup>
    <TargetFramework>${DOTNET_FRAMEWORK}</TargetFramework>
    <Nullable>enable</Nullable>
    <ImplicitUsings>enable</ImplicitUsings>
  </PropertyGroup>

</Project>
EOF

    log_success "Created .NET 11 project configuration."
fi

#*********************************************************************/
# 10. Root README
#*********************************************************************/

if [[ ! -f "$ROOT/README.md" ]]; then
    cat > "$ROOT/README.md" <<EOF
# CaseConversionAPI

High-performance cross-platform Case Conversion API.

## Technology Stack

- **Native Engine:** C++23
- **Managed API:** .NET 11
- **Build System:** CMake
- **Testing:** GoogleTest / .NET Test
- **Interop:** P/Invoke
- **Containerization:** Docker

## Project Components

- CppLib: Native conversion engine.
- DotNetAPI: Managed REST API.
- Interop: Native interoperability layer.
- tests: Automated testing infrastructure.
- scripts: Repository automation.
EOF

    log_success "Created root README.md"
else
    log_warn "Preserving existing README.md"
fi

#*********************************************************************/
# 11. Script Self-Installation
#*********************************************************************/

SCRIPT_SOURCE="${BASH_SOURCE[0]}"

if [[ -f "$SCRIPT_SOURCE" ]]; then
    TARGET_SCRIPT="$ROOT/scripts/create_structure.sh"

    mkdir -p "$ROOT/scripts"

    if [[ "$(cd "$(dirname "$SCRIPT_SOURCE")" && pwd)/$(basename "$SCRIPT_SOURCE")" != \
          "$(cd "$(dirname "$TARGET_SCRIPT")" && pwd)/$(basename "$TARGET_SCRIPT")" ]]; then
        cp "$SCRIPT_SOURCE" "$TARGET_SCRIPT"
        chmod +x "$TARGET_SCRIPT"
        log_success "Bootstrap script copied into workspace."
    fi
fi

#*********************************************************************/
# 12. Final Summary
#*********************************************************************/

log_success "=============================================="
log_success "CaseConversionAPI Workspace Created"
log_success "=============================================="

log_info "Root           : $ROOT"
log_info "C++ Standard   : C++${CXX_STANDARD}"
log_info ".NET Framework : ${DOTNET_FRAMEWORK}"
log_info "Build System   : CMake"
log_info "Native Layer   : C++23"
log_info "Managed Layer  : .NET 11"

log_info "Next steps:"
echo "  cd $ROOT"
echo "  dotnet new sln"
echo "  cmake -S . -B build"

log_success "Scaffolding completed."
