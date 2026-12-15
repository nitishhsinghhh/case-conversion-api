
# -----------------------------------------------------------------------------
# CaseConversionAPI - Multi-Stage Docker Build
#
# Backend:
#   .NET 11
#   C++23
#
# Architecture:
#   1. Build native C++ shared library.
#   2. Publish managed .NET API.
#   3. Inject native library into managed publish directory.
#   4. Run using the matching ASP.NET runtime.
#
# -----------------------------------------------------------------------------

# ============================================================================
# BUILD CONFIGURATION
# ============================================================================

ARG DOTNET_VERSION=11.0

# ============================================================================
# STAGE 1: BUILD
# ============================================================================

FROM mcr.microsoft.com/dotnet/sdk:${DOTNET_VERSION} AS build

ARG DOTNET_VERSION
ARG DOTNET_TFM=net11.0
ARG CXX_STANDARD=23
ARG CMAKE_VERSION=4.5.0

ENV DOTNET_CLI_TELEMETRY_OPTOUT=1 \
    DOTNET_NOLOGO=1 \
    DOTNET_SKIP_FIRST_TIME_EXPERIENCE=1

# -----------------------------------------------------------------------------
# 1. Install Native Build Dependencies
# -----------------------------------------------------------------------------

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential \
        cmake \
        ninja-build \
        binutils \
        file \
        python3 \
        python3-pip \
    && rm -rf /var/lib/apt/lists/*

RUN python3 -m pip install --break-system-packages \
    "cmake==${CMAKE_VERSION}"

WORKDIR /src

# -----------------------------------------------------------------------------
# 2. Copy Repository
# -----------------------------------------------------------------------------

COPY . .

# -----------------------------------------------------------------------------
# 3. Validate .NET SDK
# -----------------------------------------------------------------------------

RUN echo "========== .NET SDK ==========" \
    && dotnet --info \
    && dotnet --list-sdks

# -----------------------------------------------------------------------------
# 4. Clean Previous Native Build
# -----------------------------------------------------------------------------

RUN rm -rf Backend/CaseConversionAPI/CppLib/build

# -----------------------------------------------------------------------------
# 5. Configure Native C++ Engine
# -----------------------------------------------------------------------------

RUN cmake \
    -S Backend/CaseConversionAPI/CppLib \
    -B Backend/CaseConversionAPI/CppLib/build \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_CXX_STANDARD=${CXX_STANDARD} \
    -DCMAKE_CXX_STANDARD_REQUIRED=ON

# -----------------------------------------------------------------------------
# 6. Build Native Shared Library
# -----------------------------------------------------------------------------

RUN cmake \
    --build Backend/CaseConversionAPI/CppLib/build \
    --config Release \
    --parallel "$(nproc)"

# -----------------------------------------------------------------------------
# 7. Verify Native Shared Library
# -----------------------------------------------------------------------------

RUN set -eux; \
    BUILD_DIR="/src/Backend/CaseConversionAPI/CppLib/build"; \
    echo "========== Native Build Artifacts =========="; \
    find "${BUILD_DIR}" -maxdepth 4 \
        \( -name '*.so' -o -name '*.so.*' \) -print; \
    NATIVE_LIBRARY="$(find -L "${BUILD_DIR}" -type f \
        \( \
            -name 'libProcessStringDLL.so' \
            -o -name 'ProcessStringDLL.so' \
            -o -name 'libProcessStringDLL.so.*' \
            -o -name 'ProcessStringDLL.so.*' \
        \) -print -quit)"; \
    if [ -z "${NATIVE_LIBRARY}" ]; then \
        echo "ERROR: ProcessStringDLL shared library not found."; \
        exit 1; \
    fi; \
    echo "Native library: ${NATIVE_LIBRARY}"; \
    file "${NATIVE_LIBRARY}"; \
    nm -D --defined-only "${NATIVE_LIBRARY}" \
        | grep -E 'processStringDLL|freeString'

# -----------------------------------------------------------------------------
# 8. Publish Managed .NET API
# -----------------------------------------------------------------------------

RUN set -eux; \
    echo "========== .NET Publish =========="; \
    echo "SDK version: ${DOTNET_VERSION}"; \
    echo "Target framework: ${DOTNET_TFM}"; \
    dotnet publish \
        Backend/CaseConversionAPI/DotNetAPI \
        --configuration Release \
        --framework "${DOTNET_TFM}" \
        --output /app/publish

# -----------------------------------------------------------------------------
# 9. Inject Native ABI Bridge
# -----------------------------------------------------------------------------

RUN set -eux; \
    BUILD_DIR="/src/Backend/CaseConversionAPI/CppLib/build"; \
    DESTINATION="/app/publish/libProcessStringDLL.so"; \
    NATIVE_LIBRARY="$(find -L "${BUILD_DIR}" -type f \
        \( \
            -name 'libProcessStringDLL.so' \
            -o -name 'ProcessStringDLL.so' \
            -o -name 'libProcessStringDLL.so.*' \
            -o -name 'ProcessStringDLL.so.*' \
        \) -print -quit)"; \
    if [ -z "${NATIVE_LIBRARY}" ]; then \
        echo "ERROR: Native library unavailable for ABI injection."; \
        exit 1; \
    fi; \
    install -m 755 "${NATIVE_LIBRARY}" "${DESTINATION}"; \
    echo "========== Injected Native Library =========="; \
    ls -lah "${DESTINATION}"; \
    file "${DESTINATION}"; \
    ldd "${DESTINATION}"

# -----------------------------------------------------------------------------
# 10. Verify Published Application
# -----------------------------------------------------------------------------

RUN set -eux; \
    test -f /app/publish/DotNetAPI.dll; \
    test -f /app/publish/libProcessStringDLL.so; \
    echo "========== Publish Artifacts =========="; \
    ls -lah /app/publish

# ============================================================================
# STAGE 2: RUNTIME
# ============================================================================

FROM mcr.microsoft.com/dotnet/aspnet:${DOTNET_VERSION} AS runtime

ENV ASPNETCORE_URLS=http://+:8080 \
    DOTNET_CLI_TELEMETRY_OPTOUT=1 \
    DOTNET_NOLOGO=1

WORKDIR /app

# -----------------------------------------------------------------------------
# 11. Install Native Runtime Dependencies
# -----------------------------------------------------------------------------

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        libstdc++6 \
        libgcc-s1 \
    && rm -rf /var/lib/apt/lists/*

# -----------------------------------------------------------------------------
# 12. Copy Published Application and Native Library
# -----------------------------------------------------------------------------

COPY --from=build /app/publish/ .

# -----------------------------------------------------------------------------
# 13. Configure Native Library Permissions
# -----------------------------------------------------------------------------

RUN chmod 755 /app/libProcessStringDLL.so \
    && test -f /app/DotNetAPI.dll \
    && test -f /app/libProcessStringDLL.so

# -----------------------------------------------------------------------------
# 14. Runtime Configuration
# -----------------------------------------------------------------------------

EXPOSE 8080

# -----------------------------------------------------------------------------
# 15. Start API
# -----------------------------------------------------------------------------

ENTRYPOINT ["dotnet", "DotNetAPI.dll"]
