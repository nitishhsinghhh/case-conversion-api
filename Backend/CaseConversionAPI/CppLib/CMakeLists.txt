
# -----------------------------------------------------------------------------
# CMake Configuration - Hardware-Aware Case Conversion Engine
# Project      : StringConversion
# Component    : Cross-Platform Native Core + GoogleTest Harness
# Architecture : Static Core + Shared DLL Bridge + CLI + Test Runtime
# C++ Standard : C++23
# CMake        : 3.25+
# -----------------------------------------------------------------------------

cmake_minimum_required(VERSION 3.25)

# -----------------------------------------------------------------------------
# Project Configuration
# -----------------------------------------------------------------------------

project(StringConversion
    VERSION 1.3.0
    DESCRIPTION "Cross-platform hardware-aware string conversion engine"
    LANGUAGES CXX
)

include(CTest)
include(FetchContent)

set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

set(CMAKE_POSITION_INDEPENDENT_CODE ON)

# Consistent MSVC runtime selection.
if(MSVC)
    set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreadedDLL")
endif()

# -----------------------------------------------------------------------------
# Compiler Diagnostics
# -----------------------------------------------------------------------------

message(STATUS "Project             : ${PROJECT_NAME}")
message(STATUS "Version             : ${PROJECT_VERSION}")
message(STATUS "CMake               : ${CMAKE_VERSION}")
message(STATUS "C++ standard        : C++${CMAKE_CXX_STANDARD}")
message(STATUS "Compiler            : ${CMAKE_CXX_COMPILER_ID}")
message(STATUS "Compiler version    : ${CMAKE_CXX_COMPILER_VERSION}")
message(STATUS "Build type          : ${CMAKE_BUILD_TYPE}")

if(CMAKE_CXX_COMPILER_ID STREQUAL "GNU"
   AND CMAKE_CXX_COMPILER_VERSION VERSION_LESS 13)
    message(FATAL_ERROR "GCC 13 or newer is required for this C++23 configuration.")
endif()

if(CMAKE_CXX_COMPILER_ID MATCHES "Clang"
   AND CMAKE_CXX_COMPILER_VERSION VERSION_LESS 16)
    message(FATAL_ERROR "Clang 16 or newer is required for this C++23 configuration.")
endif()

if(MSVC AND MSVC_VERSION LESS 1936)
    message(FATAL_ERROR "MSVC 19.36 or newer is required for this configuration.")
endif()

# -----------------------------------------------------------------------------
# Shared Project Options
# -----------------------------------------------------------------------------

add_library(project_options INTERFACE)

target_compile_features(project_options INTERFACE cxx_std_23)

set_target_properties(project_options PROPERTIES
    CXX_EXTENSIONS OFF
)

if(MSVC)
    target_compile_options(project_options INTERFACE
        /W4
        /permissive-
        /Zc:__cplusplus
    )
else()
    target_compile_options(project_options INTERFACE
        -Wall
        -Wextra
        -Wpedantic
    )
endif()

# -----------------------------------------------------------------------------
# Address Sanitizer - Debug Builds
# -----------------------------------------------------------------------------

option(STRINGCONVERSION_ENABLE_ASAN
    "Enable AddressSanitizer in Debug builds"
    ON
)

function(enable_project_sanitizers target_name)

    if(NOT STRINGCONVERSION_ENABLE_ASAN)
        return()
    endif()

    if(CMAKE_BUILD_TYPE STREQUAL "Debug"
       AND CMAKE_CXX_COMPILER_ID MATCHES "GNU|Clang")

        target_compile_options(${target_name} PRIVATE
            -fsanitize=address
            -fno-omit-frame-pointer
        )

        target_link_options(${target_name} PRIVATE
            -fsanitize=address
        )

    endif()

endfunction()

# -----------------------------------------------------------------------------
# Native Static Library
# -----------------------------------------------------------------------------

set(STRINGCONVERSION_LIBRARY_SOURCES
    src/CaseConversion.cpp
    src/StringUtils.cpp
    src/UnicodeUtils.cpp
    src/UTF8Utils.cpp
    src/UTF16Utils.cpp
    src/UTF32Utils.cpp
    src/ASCIIUtils.cpp
    src/CaseMapping.cpp
    src/CharacterClassification.cpp
    src/Normalization.cpp
    src/Validation.cpp
    src/Performance.cpp
    src/MemoryUtils.cpp
    src/PlatformUtils.cpp
    src/ConversionEngine.cpp
    src/BatchProcessor.cpp
    src/StringConversion.cpp
)

add_library(StringConversionLib STATIC
    ${STRINGCONVERSION_LIBRARY_SOURCES}
)

target_include_directories(StringConversionLib
    PUBLIC
        $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/include>
)

target_link_libraries(StringConversionLib
    PUBLIC
        project_options
)

enable_project_sanitizers(StringConversionLib)

# -----------------------------------------------------------------------------
# Shared DLL Bridge
# -----------------------------------------------------------------------------

add_library(ProcessStringDLL SHARED
    src/ProcessStringDLL.cpp
)

target_link_libraries(ProcessStringDLL
    PRIVATE
        StringConversionLib
        project_options
)

target_include_directories(ProcessStringDLL
    PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}/include
)

set_target_properties(ProcessStringDLL PROPERTIES
    OUTPUT_NAME "ProcessString"
    VERSION ${PROJECT_VERSION}
    SOVERSION 1
)

enable_project_sanitizers(ProcessStringDLL)

# -----------------------------------------------------------------------------
# Command-Line Application
# -----------------------------------------------------------------------------

add_executable(app
    src/sourcecode.cpp
)

target_link_libraries(app
    PRIVATE
        StringConversionLib
        project_options
)

enable_project_sanitizers(app)

# -----------------------------------------------------------------------------
# GoogleTest Dependency
# -----------------------------------------------------------------------------

set(INSTALL_GTEST OFF CACHE BOOL "" FORCE)
set(BUILD_GMOCK OFF CACHE BOOL "" FORCE)

if(MSVC)
    set(gtest_force_shared_crt ON CACHE BOOL "" FORCE)
endif()

FetchContent_Declare(
    googletest
    GIT_REPOSITORY https://github.com/google/googletest.git
    GIT_TAG v1.15.2
    GIT_SHALLOW TRUE
)

FetchContent_MakeAvailable(googletest)

# -----------------------------------------------------------------------------
# Unit Tests
# -----------------------------------------------------------------------------

if(BUILD_TESTING)

    set(STRINGCONVERSION_TEST_SOURCES
        ../Tests/CppTests/StringConversionTests.cpp
        ../Tests/CppTests/AdvancedStringConversionTests.cpp
    )

    foreach(test_source IN LISTS STRINGCONVERSION_TEST_SOURCES)
        if(NOT EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/${test_source}")
            message(FATAL_ERROR
                "Required test source not found: ${test_source}"
            )
        endif()
    endforeach()

    add_executable(runTests
        ${STRINGCONVERSION_TEST_SOURCES}
    )

    target_link_libraries(runTests
        PRIVATE
            StringConversionLib
            project_options
            GTest::gtest_main
    )

    enable_project_sanitizers(runTests)

    include(GoogleTest)

    gtest_discover_tests(runTests
        DISCOVERY_MODE PRE_TEST
    )

endif()

# -----------------------------------------------------------------------------
# MinGW Runtime Linking
# -----------------------------------------------------------------------------

if(MINGW)

    message(STATUS "MinGW detected: applying executable runtime options")

    target_link_options(app PRIVATE
        -static
        -static-libgcc
        -static-libstdc++
    )

    if(BUILD_TESTING)
        target_link_options(runTests PRIVATE
            -static
            -static-libgcc
            -static-libstdc++
        )
    endif()

endif()

# -----------------------------------------------------------------------------
# Clang Format
# -----------------------------------------------------------------------------

find_program(CLANG_FORMAT_EXE
    NAMES clang-format-23 clang-format-16 clang-format
)

if(CLANG_FORMAT_EXE)

    message(STATUS "clang-format found: ${CLANG_FORMAT_EXE}")

    file(GLOB_RECURSE STRINGCONVERSION_FORMAT_FILES
        CONFIGURE_DEPENDS
        "${CMAKE_CURRENT_SOURCE_DIR}/src/*.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/include/*.h"
        "${CMAKE_CURRENT_SOURCE_DIR}/include/*.hpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/../Tests/CppTests/*.cpp"
    )

    add_custom_target(format
        COMMAND
            ${CLANG_FORMAT_EXE}
            -i
            ${STRINGCONVERSION_FORMAT_FILES}
        WORKING_DIRECTORY
            ${CMAKE_CURRENT_SOURCE_DIR}
        COMMENT
            "Formatting C++ source files"
        VERBATIM
    )

else()

    message(WARNING
        "clang-format not found. The format target will not be available."
    )

endif()

# -----------------------------------------------------------------------------
# Build Summary
# -----------------------------------------------------------------------------

message(STATUS "-----------------------------------------------")
message(STATUS "StringConversion configuration completed")
message(STATUS "C++ standard       : C++23")
message(STATUS "Static library     : StringConversionLib")
message(STATUS "Shared library     : ProcessStringDLL")
message(STATUS "CLI executable     : app")
message(STATUS "GoogleTest         : ${BUILD_TESTING}")
message(STATUS "AddressSanitizer   : ${STRINGCONVERSION_ENABLE_ASAN}")
message(STATUS "-----------------------------------------------")
