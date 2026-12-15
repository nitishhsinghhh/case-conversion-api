
# -----------------------------------------------------------------------------
# CMake Configuration - StringConversion Native Engine
# Project      : StringConversion
# Component    : Core Library + DLL + CLI + GoogleTest Validation
# Architecture : Cross-Platform C++23
# -----------------------------------------------------------------------------
# VERSION HISTORY
# Version | Date       | Author        | Description
# --------|------------|---------------|----------------------------------------
# 1.0.0   | 2026-04-14 | Nitish Singh  | Initial native CMake orchestration
# 1.1.0   | 2026-05-28 | Nitish Singh  | Added automated clang-format target
# 1.2.0   | 2026-12-12 | Nitish Singh  | Upgraded native engine to C++23
#                                      | Added shared DLL interop target
#                                      | Added Windows DLL export configuration
#                                      | Pinned GoogleTest dependency
# -----------------------------------------------------------------------------

cmake_minimum_required(VERSION 3.25)

cmake_policy(SET CMP0135 NEW)

project(StringConversion
    VERSION 1.2.0
    DESCRIPTION "Cross-platform C++23 String Conversion Engine"
    LANGUAGES CXX
)

option(
    STRINGCONVERSION_BUILD_TESTS
    "Build GoogleTest validation targets"
    ON
)

# -----------------------------------------------------------------------------
# C++23 Configuration
# -----------------------------------------------------------------------------

set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

set(CMAKE_POSITION_INDEPENDENT_CODE ON)

if(STRINGCONVERSION_BUILD_TESTS)
    enable_testing()
endif()

# -----------------------------------------------------------------------------
# Compiler Configuration
# -----------------------------------------------------------------------------

add_library(project_options INTERFACE)

target_compile_features(project_options
    INTERFACE
        cxx_std_23
)

if(MSVC)
    target_compile_options(project_options
        INTERFACE
            /W4
            /permissive-
            /Zc:__cplusplus
    )
else()
    target_compile_options(project_options
        INTERFACE
            -Wall
            -Wextra
            -Wpedantic
            -Wconversion
            -Wsign-conversion
    )
endif()

# -----------------------------------------------------------------------------
# Include Directories
# -----------------------------------------------------------------------------

set(STRINGCONVERSION_INCLUDE_DIR
    "${CMAKE_CURRENT_SOURCE_DIR}/include"
)

# -----------------------------------------------------------------------------
# Static Core Library
# -----------------------------------------------------------------------------

add_library(StringConversionLib STATIC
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

target_include_directories(StringConversionLib
    PUBLIC
        "${STRINGCONVERSION_INCLUDE_DIR}"
)

target_link_libraries(StringConversionLib
    PRIVATE
        project_options
)

# -----------------------------------------------------------------------------
# Shared DLL - C ABI / .NET P/Invoke
# -----------------------------------------------------------------------------

add_library(ProcessStringDLL SHARED
    src/ProcessStringDLL.cpp
)

target_include_directories(ProcessStringDLL
    PUBLIC
        "${STRINGCONVERSION_INCLUDE_DIR}"
)

# Export DLL functions when compiling ProcessStringDLL.cpp.
target_compile_definitions(ProcessStringDLL
    PRIVATE
        PROCESSSTRING_EXPORTS 
)

target_link_libraries(ProcessStringDLL
    PRIVATE
        StringConversionLib
        project_options
)

set_target_properties(ProcessStringDLL PROPERTIES
    OUTPUT_NAME "ProcessStringDLL"

    # windows: ProcessStringDLL.dll
    PREFIX ""

    # macOS: libProcessStringDLL.dylib
    VERSION "${PROJECT_VERSION}"
    SOVERSION "${PROJECT_VERSION_MAJOR}"
)

# -----------------------------------------------------------------------------
# Main CLI Application
# -----------------------------------------------------------------------------

add_executable(app
    src/sourcecode.cpp
)

target_link_libraries(app
    PRIVATE
        StringConversionLib
        project_options
)

# -----------------------------------------------------------------------------
# GoogleTest Setup 
# -----------------------------------------------------------------------------

if(STRINGCONVERSION_BUILD_TESTS)

    include(FetchContent)

    # Use the same dynamic MSVC runtime as the application.
    set(gtest_force_shared_crt ON CACHE BOOL "" FORCE)

    FetchContent_Declare(
        googletest
        GIT_REPOSITORY https://github.com/google/googletest.git
        GIT_TAG v1.17.0
        GIT_SHALLOW TRUE
    )

    FetchContent_MakeAvailable(googletest)

    # -------------------------------------------------------------------------
    # Test Executable
    # -------------------------------------------------------------------------

    set(STRINGCONVERSION_TEST_SOURCES
        "${PROJECT_SOURCE_DIR}/../Tests/CppTests/StringConversionTests.cpp"
        "${PROJECT_SOURCE_DIR}/../Tests/CppTests/AdvancedStringConversionTests.cpp"
    )

    foreach(test_source IN LISTS STRINGCONVERSION_TEST_SOURCES)
        if(NOT EXISTS "${test_source}")
            message(FATAL_ERROR
                "Test source file not found: ${test_source}"
            )
        endif()
    endforeach()

    add_executable(runTests
        ${STRINGCONVERSION_TEST_SOURCES}
    )

    target_include_directories(runTests
        PRIVATE
            "${STRINGCONVERSION_INCLUDE_DIR}"
    )

    target_link_libraries(runTests
        PRIVATE
            StringConversionLib
            GTest::gtest
            GTest::gtest_main
            project_options
    )

    # -------------------------------------------------------------------------
    # CTest Integration
    # -------------------------------------------------------------------------

    include(GoogleTest)

    gtest_discover_tests(runTests
        DISCOVERY_MODE PRE_TEST
    )

    add_test(
        NAME AllTests
        COMMAND runTests
    )

endif()

# -----------------------------------------------------------------------------
# Clang-Format Automation
# -----------------------------------------------------------------------------

find_program(CLANG_FORMAT_EXE
    NAMES clang-format clang-format-19 clang-format-18
    HINTS
        /opt/homebrew/bin
        /usr/local/bin
)

if(CLANG_FORMAT_EXE)

    message(STATUS "Found clang-format: ${CLANG_FORMAT_EXE}")

    file(GLOB_RECURSE ALL_FORMAT_FILES CONFIGURE_DEPENDS
        "${CMAKE_CURRENT_SOURCE_DIR}/src/*.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/include/*.hpp"
        "${PROJECT_SOURCE_DIR}/../Tests/CppTests/*.cpp"
    )

    if(ALL_FORMAT_FILES)
        add_custom_target(format
            COMMAND
                "${CLANG_FORMAT_EXE}"
                -i
                -style=LLVM
                ${ALL_FORMAT_FILES}
            COMMENT
                "Formatting C++ engine, application and test suites..."
            VERBATIM
        )
    endif()

else()

    message(WARNING
        "clang-format not found. Format target will not be available."
    )

endif()

# -----------------------------------------------------------------------------
# Build Summary
# -----------------------------------------------------------------------------

message(STATUS "")
message(STATUS "========== StringConversion Build ==========")
message(STATUS "Project          : ${PROJECT_NAME}")
message(STATUS "Version          : ${PROJECT_VERSION}")
message(STATUS "C++ Standard     : C++${CMAKE_CXX_STANDARD}")
message(STATUS "Compiler         : ${CMAKE_CXX_COMPILER_ID}")
message(STATUS "Compiler Version : ${CMAKE_CXX_COMPILER_VERSION}")
message(STATUS "Core Library     : StringConversionLib")
message(STATUS "Shared Library   : ProcessStringDLL")
message(STATUS "CLI              : app")
if(STRINGCONVERSION_BUILD_TESTS)
    message(STATUS "Unit Tests       : ENABLED")
else()
    message(STATUS "Unit Tests       : DISABLED")
endif()
message(STATUS "Clang Format     : ${CLANG_FORMAT_EXE}")
message(STATUS "============================================")
