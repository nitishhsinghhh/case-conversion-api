cmake_minimum_required(VERSION 3.25)

project(
    LexisEngine
    VERSION 2.0.0
    LANGUAGES CXX
)

# =========================================================
# 1. GLOBAL CONFIGURATION
# =========================================================

set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

enable_testing()

option(
    LEXIS_USE_NUSPELL
    "Enable Nuspell and ICU dictionary support"
    OFF
)

option(
    LEXIS_BUILD_TESTS
    "Build LexisCore native tests"
    ON
)

# =========================================================
# 2. OPTIONAL DICTIONARY DEPENDENCIES
# =========================================================

if(LEXIS_USE_NUSPELL)

    find_package(ICU REQUIRED COMPONENTS uc data)
    find_package(nuspell REQUIRED)

    find_library(
        NUSPELL_LIB
        NAMES nuspell
        REQUIRED
    )

endif()


# =========================================================
# NATIVE SHARED LIBRARY: LexisCore
# =========================================================

add_library(LexisCore SHARED
    src/SpellChecker.cpp
    src/LexisSpellCheckDLL.cpp
)

target_compile_definitions(LexisCore
    PUBLIC
        DICTIONARY_PATH="${CMAKE_CURRENT_SOURCE_DIR}/vocabulary/dictionary.txt"
    PRIVATE
        LEXISSPELLCHECK_EXPORTS
)

target_include_directories(LexisCore
    PUBLIC
        "${CMAKE_CURRENT_SOURCE_DIR}/include"
)

if(LEXIS_USE_NUSPELL)
    target_link_libraries(LexisCore
        PRIVATE
            ${NUSPELL_LIB}
            ICU::uc
            ICU::data
    )
endif()

set_target_properties(LexisCore PROPERTIES
    OUTPUT_NAME "LexisCore"
    CXX_STANDARD 23
    CXX_STANDARD_REQUIRED ON
)

# =========================================================
# 4. NATIVE CLI: LexisApp
# =========================================================

add_executable(
    LexisApp
    src/Export.cpp
)

target_link_libraries(
    LexisApp
    PRIVATE
        LexisCore
)

set_target_properties(
    LexisApp
    PROPERTIES
        BUILD_WITH_INSTALL_RPATH TRUE
        INSTALL_RPATH "@loader_path"
)

# =========================================================
# 5. GOOGLE TEST DEPENDENCY
# =========================================================

if(LEXIS_BUILD_TESTS)

    include(FetchContent)

    # Build GoogleTest from one consistent source.
    set(
        BUILD_GMOCK
        OFF
        CACHE BOOL "Disable GoogleMock"
        FORCE
    )

    set(
        INSTALL_GTEST
        OFF
        CACHE BOOL "Disable GoogleTest installation"
        FORCE
    )

    FetchContent_Declare(
        googletest
        GIT_REPOSITORY
            https://github.com/google/googletest.git
        GIT_TAG
            v1.17.0
        GIT_SHALLOW
            TRUE
    )

    FetchContent_MakeAvailable(googletest)

    # =====================================================
    # 6. NATIVE TEST EXECUTABLE
    # =====================================================

    add_executable(
        runLexisTests
        "${PROJECT_SOURCE_DIR}/../../tests/Lexis.Core.Tests/SpellCheckerTests.cpp"
    )

    target_compile_features(
        runLexisTests
        PRIVATE
            cxx_std_23
    )

    target_link_libraries(
        runLexisTests
        PRIVATE
            LexisCore
            GTest::gtest_main
    )

    # GoogleTest include directories are propagated through
    # the imported target. LexisCore also exports its headers.

    include(GoogleTest)

    gtest_discover_tests(
        runLexisTests
        DISCOVERY_MODE PRE_TEST
    )

endif()