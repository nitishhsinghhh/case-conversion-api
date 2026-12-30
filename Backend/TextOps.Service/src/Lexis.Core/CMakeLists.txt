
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
# 2. NATIVE SHARED LIBRARY: LexisCore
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

set_target_properties(LexisCore PROPERTIES
    OUTPUT_NAME "LexisCore"
    CXX_STANDARD 23
    CXX_STANDARD_REQUIRED ON
)

# =========================================================
# 3. OPTIONAL DICTIONARY DEPENDENCIES
# =========================================================

if(LEXIS_USE_NUSPELL)

    find_package(PkgConfig REQUIRED)
    find_package(ICU REQUIRED COMPONENTS uc data)

    pkg_check_modules(NUSPELL REQUIRED IMPORTED_TARGET nuspell)

    target_link_libraries(LexisCore
        PRIVATE
            ICU::uc
            ICU::data
            PkgConfig::NUSPELL
    )

    target_compile_definitions(LexisCore
        PRIVATE
            LEXIS_USE_NUSPELL
    )

endif()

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

if(APPLE)
    set_target_properties(LexisApp PROPERTIES
        BUILD_WITH_INSTALL_RPATH TRUE
        INSTALL_RPATH "@loader_path"
    )
elseif(UNIX)
    set_target_properties(LexisApp PROPERTIES
        BUILD_WITH_INSTALL_RPATH TRUE
        INSTALL_RPATH "$ORIGIN"
    )
endif()

# =========================================================
# 5. GOOGLE TEST DEPENDENCY
# =========================================================

if(LEXIS_BUILD_TESTS)

    include(FetchContent)

    set(BUILD_GMOCK OFF CACHE BOOL "Disable GoogleMock" FORCE)
    set(INSTALL_GTEST OFF CACHE BOOL "Disable GoogleTest installation" FORCE)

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

    include(GoogleTest)

    if(CMAKE_CROSSCOMPILING)
        # Do not execute a foreign-platform test executable
        # during CMake test discovery.
        add_test(
            NAME LexisCore.CrossCompile
            COMMAND $<TARGET_FILE:runLexisTests>
        )
    else()
        gtest_discover_tests(
            runLexisTests
            DISCOVERY_MODE PRE_TEST
        )
    endif()

endif()
