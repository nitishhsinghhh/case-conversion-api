# C++23 Native Build & Cross-Platform Execution Guide

This guide explains how to build, test, and package the Hardware-Aware Case Conversion Engine using the local C++23 runner, native platform orchestrator, and Docker-based cross-platform build pipeline.

The build system targets three platforms:

- macOS ARM64
- Linux x86-64
- Windows x86-64

The project uses CMake, C++23, GoogleTest, MinGW-w64, Docker, Wine, and Xvfb.

## 1. Project Structure

```text
case-conversion-api/
│
└── Backend/
    └── CaseConversionAPI/
        └── CppLib/
            │
            ├── CMakeLists.txt
            ├── CMakeListsLocalApp.txt
            │
            ├── Scripts/
            │   ├── run-local-context.sh
            │   ├── orchestrate-native.sh
            │   ├── orchestrate-native-docker.sh
            │   └── Dockerfile
            │
            ├── build/
            │   ├── macos-latest/
            │   ├── ubuntu-latest/
            │   ├── windows-latest/
            │   └── docker_temp/
            │
            ├── StringConversionLib/
            └── ...
```

## 2. Prerequisites

### macOS

- macOS on Apple Silicon or Intel
- Xcode Command Line Tools
- CMake
- Git
- Homebrew

Verify installations:

```bash
clang++ --version
cmake --version
git --version
```

Install missing tools:

```bash
xcode-select --install
brew install cmake
```

### Docker

Install Docker Desktop or configure a supported Docker runtime such as Colima.

Verify the installation:

```bash
docker --version
docker info
```

Ensure the Docker daemon is running before starting the Docker pipeline.

## 3. Navigate to the Repository

```bash
cd ~/Documents/Projects/case-conversion-api
```

Define the scripts directory:

```bash
SCRIPTS="Backend/CaseConversionAPI/CppLib/Scripts"
```

## 4. Make Scripts Executable

Run once:

```bash
chmod +x "$SCRIPTS/run-local-context.sh"
chmod +x "$SCRIPTS/orchestrate-native.sh"
chmod +x "$SCRIPTS/orchestrate-native-docker.sh"
```

## 5. Run the Local C++23 Application

The local context runner configures and builds the application using the local CMake configuration.

```bash
./"$SCRIPTS"/run-local-context.sh
```

Expected workflow:

1. Synchronize the local workspace context.
2. Configure the local application build.
3. Compile using C++23.
4. Execute the interactive CLI.
5. Restore any temporarily modified build configuration, if applicable.

This runner is intended for local development and application execution.

## 6. Run Native Platform Builds

The native orchestrator builds the C++23 project for a selected target platform.

### macOS ARM64

```bash
./"$SCRIPTS"/orchestrate-native.sh macos-latest
```

### Linux x86-64

Run from a compatible Linux environment:

```bash
./"$SCRIPTS"/orchestrate-native.sh ubuntu-latest
```

### Windows x86-64

Run from a Windows environment with the required compiler and CMake toolchain:

```bash
bash ./Backend/CaseConversionAPI/CppLib/Scripts/orchestrate-native.sh windows-latest
```

Alternatively, build Windows artifacts from Linux using MinGW-w64 through the Docker pipeline.

### Expected build outputs

```text
CppLib/build/
│
├── macos-latest/
│   ├── app
│   ├── runTests
│   └── libProcessStringDLL.dylib
│
├── ubuntu-latest/
│   ├── app
│   ├── runTests
│   └── libProcessStringDLL.so
│
└── windows-latest/
    ├── app.exe
    ├── runTests.exe
    └── libProcessStringDLL.dll
```

Actual executable and library locations depend on the CMake target configuration.

## 7. Run the Docker Cross-Platform Pipeline

The Docker orchestrator automates native macOS building (when running on macOS), Linux building, Windows cross-compilation, test validation, and artifact extraction.

Ensure Docker is running.

From the repository root:

```bash
./"$SCRIPTS"/orchestrate-native-docker.sh
```

Expected workflow:

1. Validate the workspace and Docker environment.
2. Build macOS ARM64 artifacts locally when running on macOS.
3. Build the Docker image using the supplied Dockerfile.
4. Build Linux native artifacts using CMake.
5. Cross-compile Windows artifacts using MinGW-w64.
6. Execute Windows GoogleTests using Wine and Xvfb.
7. Extract generated build artifacts from the Docker image.
8. Copy platform libraries into the distribution directory.
9. Clean up temporary containers and extraction directories.

### Build the Docker image manually

Run from the repository root:

```bash
docker build \
  --platform linux/amd64 \
  --build-arg CXX_STANDARD=23 \
  --progress=plain \
  -t cpp-native-cross \
  -f "$SCRIPTS/Dockerfile" \
  .
```

### Inspect the Docker image

```bash
docker images cpp-native-cross
```

### Inspect generated native libraries

```bash
find Backend/CaseConversionAPI/CppLib/build \
  -type f \
  \( -name "*.so" -o -name "*.dll" -o -name "*.dylib" \)
```

## 8. Run Unit Tests

### macOS

```bash
ctest \
  --test-dir Backend/CaseConversionAPI/CppLib/build/macos-latest \
  --build-config Release \
  --output-on-failure
```

### Linux

```bash
ctest \
  --test-dir Backend/CaseConversionAPI/CppLib/build/ubuntu-latest \
  --build-config Release \
  --output-on-failure
```

### Windows

Run from a native Windows environment:

```powershell
ctest `
  --test-dir Backend/CaseConversionAPI/CppLib/build/windows-latest `
  --build-config Release `
  --output-on-failure
```

The Dockerfile separately executes the Windows GoogleTest executable through Wine and Xvfb.

## 9. Verify C++23 Compilation

CMake should receive the following configuration for every platform:

```bash
-DCMAKE_CXX_STANDARD=23
-DCMAKE_CXX_STANDARD_REQUIRED=ON
-DCMAKE_CXX_EXTENSIONS=OFF
```

The Docker build accepts:

```bash
--build-arg CXX_STANDARD=23
```

The Dockerfile forwards this value into its build environment. The native orchestrator must still pass the corresponding CMake arguments to every configuration.

### Inspect macOS compile commands

```bash
grep -n -- '-std=c++23' \
  Backend/CaseConversionAPI/CppLib/build/macos-latest/compile_commands.json
```

If the compiler uses a different equivalent standard flag, inspect the actual compiler invocation.

Repeat the check for Linux and Windows after their builds complete.

## 10. Clean Build Artifacts

To remove generated build directories:

```bash
rm -rf Backend/CaseConversionAPI/CppLib/build/*
```

To remove the Docker image:

```bash
docker rmi cpp-native-cross
```

These commands remove generated outputs. Run them only when you no longer need the existing artifacts.

## 11. Recommended Execution Sequence

For normal development on macOS:

```bash
# 1. Navigate to repository root
cd ~/Documents/Projects/case-conversion-api

# 2. Define scripts directory
SCRIPTS="Backend/CaseConversionAPI/CppLib/Scripts"

# 3. Ensure executable permissions
chmod +x "$SCRIPTS"/*.sh

# 4. Run local C++23 application
./"$SCRIPTS"/run-local-context.sh

# 5. Run complete native and Docker cross-platform pipeline
./"$SCRIPTS"/orchestrate-native-docker.sh

# 6. Verify macOS unit tests
ctest \
  --test-dir Backend/CaseConversionAPI/CppLib/build/macos-latest \
  --build-config Release \
  --output-on-failure

# 7. Inspect generated libraries
find Backend/CaseConversionAPI/CppLib/build \
  -type f \
  \( -name "*.so" -o -name "*.dll" -o -name "*.dylib" \)
```

The Docker orchestrator already invokes the native macOS build when executed on macOS. Therefore, there is no need to run `orchestrate-native.sh macos-latest` separately before it.

## 12. Build Pipeline Architecture

```text
                       Source Code
                            |
                            v
                    C++23 CMake Project
                            |
                 +----------+----------+
                 |                     |
                 v                     v
          Local Context Runner   Docker Orchestrator
                 |                     |
                 v                     v
          Interactive CLI        macOS ARM64 Build
                                       |
                                       v
                                Docker Build
                                       |
                           +-----------+-----------+
                           |                       |
                           v                       v
                      Linux x86-64           Windows x86-64
                           |                       |
                           v                       v
                       GoogleTest              MinGW-w64
                                                   |
                                                   v
                                             Wine + Xvfb
                                                   |
                                                   v
                                          Windows GoogleTests
                           |                       |
                           +-----------+-----------+
                                       |
                                       v
                                 Artifact Export
                                       |
                                       v
                           Cross-Platform Libraries
```

## 13. Validation Results

### macOS ARM64 — 12 December 2026

The native build completed successfully on the MacBook Air M2.

| Validation | Result |
|---|---|
| CMake configuration | Passed |
| C++23 compilation | Passed |
| clang-format target | Passed |
| StringConversionLib | Built |
| ProcessStringDLL | Built |
| CLI application | Built |
| GoogleTest executable | Built |
| CTest | Passed |
| Registered CTest tests | 1/1 passed |

The native build reported:

```text
C++23 Native Build Workflow Completed
Target       : macos-latest
Build        : Release
Standard     : C++23
Workers      : 4
```

## 14. Important Engineering Notes

- All platform builds must explicitly require ISO C++23.
- `CMAKE_CXX_STANDARD_REQUIRED=ON` prevents CMake from silently selecting an older standard.
- `CMAKE_CXX_EXTENSIONS=OFF` requests standard C++ rather than compiler-specific GNU extensions.
- MinGW-w64 must be selected through the Windows CMake toolchain configuration.
- Wine provides useful Windows test execution inside Linux containers, but does not replace native Windows validation.
- CTest requires the CMake project to register tests through `enable_testing()` and `add_test()`.
- Docker builds targeting `linux/amd64` on Apple Silicon may use emulation and can be slower than native execution.
- Verify generated artifacts and their architectures before publishing or distributing them.
- Keep the Docker build context at the repository root so all required source files are available.

---

**Build Objective:** Produce, test, and package consistent C++23 native libraries for macOS, Linux, and Windows using a reproducible CMake-based build pipeline.
