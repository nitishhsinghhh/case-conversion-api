# -----------------------------------------------------------------------------
# TextOps.Service - Multi-Platform Native Build Environment
# Component: Lexis.Core
# Version: 1.0
#
# Architecture:
#   - Linux AMD64 native compilation
#   - Windows MinGW-w64 cross-compilation
#   - C++23 enforcement
#   - Linux GoogleTest / CTest validation
#   - Windows GoogleTest validation through Wine (when configured)
#   - Native artifact extraction
# -----------------------------------------------------------------------------

ARG TARGET_PLATFORM=linux/amd64
ARG CXX_STANDARD=23

# -----------------------------------------------------------------------------
# STAGE 1: BUILD ENVIRONMENT
# -----------------------------------------------------------------------------

FROM --platform=${TARGET_PLATFORM} debian:bookworm-slim AS build-env

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

ARG CXX_STANDARD=23
ARG BUILD_CONFIGURATION=Release

ENV CXX_STANDARD=${CXX_STANDARD}
ENV CMAKE_CXX_STANDARD=${CXX_STANDARD}
ENV CMAKE_CXX_STANDARD_REQUIRED=ON
ENV CMAKE_CXX_EXTENSIONS=OFF
ENV BUILD_CONFIGURATION=${BUILD_CONFIGURATION}
ENV DEBIAN_FRONTEND=noninteractive

# -----------------------------------------------------------------------------
# STEP 0: INSTALL NATIVE AND CROSS-COMPILATION TOOLCHAINS
# -----------------------------------------------------------------------------

RUN dpkg --add-architecture i386 && \
    apt-get update && \
    apt-get install -y --no-install-recommends \
        build-essential \
        cmake \
        git \
        ninja-build \
        pkg-config \
        mingw-w64 \
        gcc-mingw-w64-x86-64 \
        g++-mingw-w64-x86-64 \
        libicu-dev \
        libnuspell-dev \
        wine \
        wine64 \
        wine32 \
        xvfb \
        xauth \
        ca-certificates \
        file \
        binutils \
    && rm -rf /var/lib/apt/lists/*

# -----------------------------------------------------------------------------
# STEP 1: COPY TEXTOPS.SERVICE SOURCE
# -----------------------------------------------------------------------------

WORKDIR /src

COPY . .

RUN chmod +x scripts/orchestrate-native.sh

# -----------------------------------------------------------------------------
# STEP 2: BUILD LINUX ARTIFACTS (.SO)
# -----------------------------------------------------------------------------

RUN echo "===== Building Linux C++${CXX_STANDARD} artifacts =====" && \
    bash -x scripts/orchestrate-native.sh

# -----------------------------------------------------------------------------
# STEP 3: BUILD WINDOWS ARTIFACTS (.DLL)
# -----------------------------------------------------------------------------

RUN echo "===== Building Windows C++${CXX_STANDARD} artifacts =====" && \
    WIN_BUILD_DIR="/src/src/Lexis.Core/build/windows-latest" && \
    cmake --fresh \
        -S /src/src/Lexis.Core \
        -B "${WIN_BUILD_DIR}" \
        -DCMAKE_BUILD_TYPE="${BUILD_CONFIGURATION}" \
        -DCMAKE_SYSTEM_NAME=Windows \
        -DCMAKE_SYSTEM_PROCESSOR=x86_64 \
        -DCMAKE_C_COMPILER=x86_64-w64-mingw32-gcc \
        -DCMAKE_CXX_COMPILER=x86_64-w64-mingw32-g++ \
        -DCMAKE_RC_COMPILER=x86_64-w64-mingw32-windres \
        -DCMAKE_CXX_STANDARD="${CXX_STANDARD}" \
        -DCMAKE_CXX_STANDARD_REQUIRED=ON \
        -DCMAKE_CXX_EXTENSIONS=OFF \
        -DCMAKE_SHARED_LIBRARY_PREFIX="" \
        -DLEXIS_USE_NUSPELL=OFF \
        -DLEXIS_BUILD_TESTS=OFF && \
    cmake --build "${WIN_BUILD_DIR}" \
        --config "${BUILD_CONFIGURATION}" \
        --parallel && \
    echo "===== Inspecting Windows build artifacts =====" && \
    find "${WIN_BUILD_DIR}" -maxdepth 4 -type f -name '*.dll' -print && \
    WIN_DLL="$(find "${WIN_BUILD_DIR}" -type f \( -name 'LexisCore.dll' -o -name 'libLexisCore.dll' \) | head -n 1)" && \
    test -n "${WIN_DLL}" && test -s "${WIN_DLL}" && \
    if [ "${WIN_DLL}" != "${WIN_BUILD_DIR}/LexisCore.dll" ]; then \
        cp -f "${WIN_DLL}" "${WIN_BUILD_DIR}/LexisCore.dll"; \
    fi && \
    file "${WIN_BUILD_DIR}/LexisCore.dll" && \
    x86_64-w64-mingw32-objdump -p "${WIN_BUILD_DIR}/LexisCore.dll" | grep -A 20 "Export Table" || true

# -----------------------------------------------------------------------------
# STEP 4: LINUX TEST VALIDATION
# -----------------------------------------------------------------------------

RUN echo "===== Running Linux CTest suite =====" && \
    ctest \
        --test-dir /src/src/Lexis.Core/build/ubuntu-latest \
        -C "${BUILD_CONFIGURATION}" \
        --output-on-failure

# -----------------------------------------------------------------------------
# STEP 5: WINDOWS TEST VALIDATION
# -----------------------------------------------------------------------------
# Enable this section after confirming the Windows GoogleTest executable
# name and its runtime dependencies in the Lexis.Core build output.

# -----------------------------------------------------------------------------
# STEP 6: ARTIFACT VALIDATION
# -----------------------------------------------------------------------------

WORKDIR /src

RUN echo "===== Validating Linux artifact =====" && \
    test -s src/Lexis.Core/build/ubuntu-latest/libLexisCore.so && \
    echo "Linux artifact found." && \
    echo "===== Validating Windows artifact =====" && \
    test -s src/Lexis.Core/build/windows-latest/LexisCore.dll && \
    echo "Windows artifact found." && \
    echo "===== Native artifact validation completed ====="

# -----------------------------------------------------------------------------
# STAGE 2: ARTIFACT EXPORT
# -----------------------------------------------------------------------------

FROM build-env AS artifact-export

WORKDIR /src