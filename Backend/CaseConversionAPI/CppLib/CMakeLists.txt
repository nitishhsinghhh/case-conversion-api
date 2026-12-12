
# -----------------------------------------------------------------------------
# CMake Configuration - StringConversion Native Engine
# Project      : StringConversion
# Component    : Core Library + CLI + GoogleTest Validation
# Architecture : Static Library + CLI + Test Runtime
# C++ Standard : C++23
# CMake        : 3.25+
# -----------------------------------------------------------------------------
# VERSION HISTORY
# Version | Date       | Description
# --------|------------|-----------------------------------------------
# 1.0.0   | 2026-04-14 | Initial native CMake orchestration
# 1.1.0   | 2026-05-28 | Added recursive clang-format automation
# 2.0.0   | 2026-12-12 | Migrated native engine to C++23
#                      | Improved cross-platform build and test setup
# -----------------------------------------------------------------------------

cmake_minimum_required(VERSION 3.25)

cmake_policy(SET CMP0135 NEW)

project(StringConversion
    VERSION 2.0.0
    DESCRIPTION "Cross-platform String Conversion Engine"
    LANGUAGES CXX
)

# -----------------------------------------------------------------------------
# Global Build Configuration
# -----------------------------------------------------------------------------

include(CTest)
include(FetchContent)

set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

set(CMAKE_POSITION_INDEPENDENT_CODE ON)

message(STATUS "-----------------------------------------------")
message(STATUS "Project          : ${PROJECT_NAME}")
message(STATUS "Version          : ${PROJECT_VERSION}")
message(STATUS "CMake            : ${CMAKE_VERSION}")
message(STATUS "C++ Standard     : C++${CMAKE_CXX_STANDARD}")
message(STATUS "Compiler         : ${CMAKE_CXX_COMPILER_ID}")
message(STATUS "Compiler Version : ${CMAKE_CXX_COMPILER_VERSION}")
message(STATUS "Build Type       : ${CMAKE_BUILD_TYPE}")
message(STATUS "-----------------------------------------------")

# -----------------------------------------------------------------------------
# Compiler Configuration
# -----------------------------------------------------------------------------

add_library(project_options INTERFACE)

target_compile_features(project_options INTERFACE cxx_std_23)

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
# Address Sanitizer
# -----------------------------------------------------------------------------

option(
    STRINGCONVERSION_ENABLE_ASAN
    "Enable AddressSanitizer in Debug builds"
    ON
)

function(enable_project_sanitizers target_name)

    if(NOT STRINGCONVERSION_ENABLE_ASAN)
        return()
    endif()

    if(CMAKE_BUILD_TYPE STREQUAL "Debug"
       AND CMAKE_CXX_COMPILER_ID MATCHES "GNU|Clang|AppleClang")

        target_compile_options(${target_name} PRIVATE
            -fsanitize=address
            -fno-omit-frame-pointer
        )

        target_link_options(${target_name} PRIVATE
            -fsanitize=address
        )

        message(STATUS "AddressSanitizer enabled: ${target_name}")

    endif()

endfunction()

# -----------------------------------------------------------------------------
# Native Library Source Files
# -----------------------------------------------------------------------------

set(STRINGCONVERSION_LIBRARY_SOURCES

    src/AlternatingCaseConversion.cpp
    src/CapitalizeWordsConversion.cpp
    src/Client.cpp
    src/ConversionResult.cpp
    src/InvertWordsConversion.cpp
    src/KebabCaseConversion.cpp
    src/LeetSpeakConversion.cpp
    src/LowerCaseConversion.cpp
    src/ProcessString.cpp
    src/RemoveSpacesConversion.cpp
    src/RemoveVowelsConversion.cpp
    src/ReverseConversion.cpp
    src/SentenceCaseConversion.cpp
    src/SnakeCaseConversion.cpp
    src/StringConversionFactory.cpp
    src/ToggleCaseConversion.cpp
    src/UpperCaseConversion.cpp

)

# -----------------------------------------------------------------------------
# Validate Native Sources
# -----------------------------------------------------------------------------

foreach(source_file IN LISTS STRINGCONVERSION_LIBRARY_SOURCES)

    if(NOT EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/${source_file}")

        message(FATAL_ERROR
            "Native source file does not exist: ${source_file}"
        )

    endif()

endforeach()

# -----------------------------------------------------------------------------
# Static Library
# -----------------------------------------------------------------------------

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
# Shared Library / DLL Bridge
# -----------------------------------------------------------------------------

add_library(ProcessStringDLL SHARED
    src/ProcessStringDLL.cpp
)

target_include_directories(ProcessStringDLL
    PUBLIC
        ${CMAKE_CURRENT_SOURCE_DIR}/include
)

target_link_libraries(ProcessStringDLL
    PRIVATE
        StringConversionLib
        project_options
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
# GoogleTest Configuration
# -----------------------------------------------------------------------------

option(
    STRINGCONVERSION_BUILD_TESTS
    "Build StringConversion GoogleTest suite"
    ON
)

if(STRINGCONVERSION_BUILD_TESTS)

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

    # -------------------------------------------------------------------------
    # Test Source Files
    # -------------------------------------------------------------------------

    set(STRINGCONVERSION_TEST_SOURCES

        ../Tests/CppTests/StringConversionTests.cpp
        ../Tests/CppTests/AdvancedStringConversionTests.cpp

    )

    foreach(test_source IN LISTS STRINGCONVERSION_TEST_SOURCES)

        if(NOT EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/${test_source}")

            message(FATAL_ERROR
                "Required test source does not exist: ${test_source}"
            )

        endif()

    endforeach()

    # -------------------------------------------------------------------------
    # Test Executable
    # -------------------------------------------------------------------------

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

    # -------------------------------------------------------------------------
    # Test Discovery
    # -------------------------------------------------------------------------

    include(GoogleTest)

    gtest_discover_tests(runTests
        DISCOVERY_MODE PRE_TEST
    )

endif()

# -----------------------------------------------------------------------------
# MinGW Runtime Linking
# -----------------------------------------------------------------------------

if(MINGW)

    message(STATUS "MinGW detected")

    target_link_options(app PRIVATE
        -static
        -static-libgcc
        -static-libstdc++
    )

    if(STRINGCONVERSION_BUILD_TESTS)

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
    NAMES
        clang-format-23
        clang-format-20
        clang-format-19
        clang-format-18
        clang-format-17
        clang-format-16
        clang-format
    HINTS
        /opt/homebrew/bin
        /usr/local/bin
)

if(CLANG_FORMAT_EXE)

    message(STATUS "clang-format: ${CLANG_FORMAT_EXE}")

    file(GLOB_RECURSE STRINGCONVERSION_FORMAT_FILES
        CONFIGURE_DEPENDS
        "${CMAKE_CURRENT_SOURCE_DIR}/src/*.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/include/*.h"
        "${CMAKE_CURRENT_SOURCE_DIR}/include/*.hpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/../Tests/CppTests/*.cpp"
    )

    if(STRINGCONVERSION_FORMAT_FILES)

        add_custom_target(format
            COMMAND
                ${CLANG_FORMAT_EXE}
                -i
                -style=LLVM
                ${STRINGCONVERSION_FORMAT_FILES}

            WORKING_DIRECTORY
                ${CMAKE_CURRENT_SOURCE_DIR}

            COMMENT
                "Formatting native engine and test sources"

            VERBATIM
        )

    endif()

else()

    message(WARNING
        "clang-format not found. Format target unavailable."
    )

endif()

# -----------------------------------------------------------------------------
# Build Summary
# -----------------------------------------------------------------------------

message(STATUS "")
message(STATUS "-----------------------------------------------")
message(STATUS "StringConversion Configuration Completed")
message(STATUS "-----------------------------------------------")
message(STATUS "C++ Standard       : C++${CMAKE_CXX_STANDARD}")
message(STATUS "Static Library     : StringConversionLib")
message(STATUS "Shared Library     : ProcessStringDLL")
message(STATUS "CLI Executable     : app")
message(STATUS "GoogleTest         : ${STRINGCONVERSION_BUILD_TESTS}")
message(STATUS "AddressSanitizer   : ${STRINGCONVERSION_ENABLE_ASAN}")
message(STATUS "Clang Format       : ${CLANG_FORMAT_EXE}")
message(STATUS "-----------------------------------------------")
