# TextOps.Service - .NET 11 + C++23 microservice

ARG DOTNET_VERSION=11.0

FROM mcr.microsoft.com/dotnet/sdk:${DOTNET_VERSION} AS build

ARG DOTNET_TFM=net11.0
ARG CXX_STANDARD=23

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential cmake ninja-build libicu-dev nuspell \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /src/TextOps.Source
COPY . .

RUN cmake \
    -S src/Lexis.Core \
    -B src/Lexis.Core/build/docker \
    -DCMAKE_BUILD_TYPE=Release \
    "-DCMAKE_CXX_STANDARD=${CXX_STANDARD}" \
    -DCMAKE_CXX_STANDARD_REQUIRED=ON \
    -DCMAKE_CXX_EXTENSIONS=OFF

RUN cmake \
    --build src/Lexis.Core/build/docker \
    --config Release \
    --parallel "$(nproc)"

RUN dotnet publish \
    src/TextOps.Api \
    --configuration Release \
    --framework "${DOTNET_TFM}" \
    --output /app/publish

RUN find src/Lexis.Core/build/docker \
    -name "libLexisCore.so" -exec install -m 755 {} /app/publish/libLexisCore.so \; \
    -quit

FROM mcr.microsoft.com/dotnet/aspnet:${DOTNET_VERSION} AS runtime

ENV ASPNETCORE_URLS=http://+:5001 \
    ASPNETCORE_ENVIRONMENT=Production

WORKDIR /app
COPY --from=build /app/publish/ ./

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        curl libicu-dev nuspell \
    && rm -rf /var/lib/apt/lists/*

RUN test -f /app/TextOps.Api.dll \
    && test -f /app/libLexisCore.so

EXPOSE 5001
ENTRYPOINT ["dotnet", "TextOps.Api.dll"]
