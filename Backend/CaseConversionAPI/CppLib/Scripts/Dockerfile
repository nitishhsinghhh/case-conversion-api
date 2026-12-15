
# -----------------------------------------------------------------------------
# Microsoft Azure Container Registry / .NET Microservices Template
# Project:     Hardware-Aware Case Conversion Engine
# Component:   Multi-Platform Native Orchestrator (Linux + Windows)
# Documentation: https://github.com/nitishhsinghhh/case-conversion-api
# -----------------------------------------------------------------------------
# VERSION HISTORY
# Version | Date       | Author       | Description
# --------|------------|--------------|----------------------------------------
# 1.0.0   | 2026-05-14 | Nitish Singh | Initial orchestration layer.
# 1.1.0   | 2026-05-14 | Nitish Singh | Integrated MinGW-w64 cross-builds.
# 1.2.0   | 2026-05-30 | Nitish Singh | Added Wine + Xvfb Windows test validation.
# 1.3.0   | 2026-12-12 | Nitish Singh | Added explicit C++23 configuration.
# 1.3.1   | 2026-12-12 | Nitish Singh | Fixed Dockerfile SHELL instruction order.
# -----------------------------------------------------------------------------
# ARCHITECTURAL STRATEGY:
# * Headless Build Vessel: Produces binaries, not a running service.
# * Cross-Compilation: MinGW-w64 targets Windows from Linux.
# * C++ Standard: Requires ISO C++23 through CMake configuration.
# * Validation: Executes Windows GoogleTests through Wine + Xvfb.
# * Artifact Extraction: Exposes build artifacts for host-side consumption.
# -----------------------------------------------------------------------------

# -----------------------------------------------------------------------------
# GLOBAL BUILD ARGUMENTS
# -----------------------------------------------------------------------------

ARG TARGET_PLATFORM=linux/amd64
ARG CXX_STANDARD=23

# -----------------------------------------------------------------------------
# STAGE 1: BUILD ENVIRONMENT
# -----------------------------------------------------------------------------

FROM --platform=${TARGET_PLATFORM} mcr.microsoft.com/dotnet/sdk:8.0 AS build-env

# Bash with pipefail ensures pipeline failures are propagated.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

ARG CXX_STANDARD=23

ENV CXX_STANDARD=${CXX_STANDARD}
ENV CMAKE_CXX_STANDARD=${CXX_STANDARD}
ENV CMAKE_CXX_STANDARD_REQUIRED=ON
ENV CMAKE_CXX_EXTENSIONS=OFF
ENV DEBIAN_FRONTEND=noninteractive

# -----------------------------------------------------------------------------
# STEP 0: INSTALL NATIVE AND CROSS-COMPILATION TOOLCHAINS
# -----------------------------------------------------------------------------

RUN dpkg --add-architecture i386 && \
    apt-get update && \
    apt-get install -y --no-install-recommends \
        build-essential \
        cmake \
        ninja-build \
        mingw-w64 \
        wine \
        wine64 \
        wine32 \
        xvfb \
        xauth \
        ca-certificates \
        file \
    && rm -rf /var/lib/apt/lists/*

# -----------------------------------------------------------------------------
# STEP 1: COPY SOURCE REPOSITORY
# -----------------------------------------------------------------------------

WORKDIR /src

COPY . .

RUN chmod +x \
    Backend/CaseConversionAPI/CppLib/Scripts/orchestrate-native.sh

# -----------------------------------------------------------------------------
# STEP 2: BUILD LINUX ARTIFACTS (.SO)
# -----------------------------------------------------------------------------

RUN echo "===== Building Linux native artifacts with C++${CXX_STANDARD} =====" && \
    ./Backend/CaseConversionAPI/CppLib/Scripts/orchestrate-native.sh ubuntu-latest

# -----------------------------------------------------------------------------
# STEP 3: BUILD WINDOWS ARTIFACTS (.DLL) USING MINGW-W64
# -----------------------------------------------------------------------------

RUN echo "===== Building Windows native artifacts with C++${CXX_STANDARD} =====" && \
    ./Backend/CaseConversionAPI/CppLib/Scripts/orchestrate-native.sh windows-latest

# -----------------------------------------------------------------------------
# STEP 4: VALIDATE WINDOWS GOOGLETEST USING WINE + XVFB
# -----------------------------------------------------------------------------

WORKDIR /src/Backend/CaseConversionAPI/CppLib/build/windows-latest

ENV WINEPREFIX=/root/.wine
ENV WINEARCH=win64
ENV WINEDEBUG=-all
ENV WINEDLLOVERRIDES="mscoree,mshtml="

RUN set -euo pipefail && \
    echo "===== Checking Windows test executable =====" && \
    test -f ./runTests.exe && \
    echo "===== Initializing Wine environment =====" && \
    xvfb-run -a wineboot --init && \
    echo "===== Running Windows GoogleTests via Wine =====" && \
    if ! xvfb-run -a wine ./runTests.exe --gtest_color=yes 2>&1 | tee gtest_internal.log; then \
        echo "===== WINDOWS GOOGLETEST FAILED ====="; \
        cat gtest_internal.log; \
        exit 1; \
    fi && \
    echo "===== Windows GoogleTests Passed ====="

# -----------------------------------------------------------------------------
# STEP 5: RESET WORKING DIRECTORY
# -----------------------------------------------------------------------------

WORKDIR /src

# -----------------------------------------------------------------------------
# STAGE 2: ARTIFACT EXPORT
# -----------------------------------------------------------------------------

FROM --platform=${TARGET_PLATFORM} mcr.microsoft.com/dotnet/aspnet:8.0 AS runtime

WORKDIR /app

# Export all generated platform build artifacts.
COPY --from=build-env \
    /src/Backend/CaseConversionAPI/CppLib/build \
    /src/Backend/CaseConversionAPI/CppLib/build

# No ENTRYPOINT:
# This image is used as an artifact source for docker cp.
# It is not intended to run as an application service.
