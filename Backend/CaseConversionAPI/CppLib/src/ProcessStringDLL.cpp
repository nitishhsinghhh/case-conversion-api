
// SPDX-License-Identifier: Apache-2.0
/**************************************************************************************************
 * File         : ProcessStringDLL.cpp
 * Author       : Nitish Singh
 * Created      : 2026-04-11
 *
 * Copyright (c) 2016-2026 Nitish Singh
 * Licensed under the Apache License, Version 2.0.
 * See LICENSE file in project root for license information.
 *
 * Module       : Core/Interop
 * Component    : Case Conversion Engine
 * Thread Safe  : Yes (subject to thread safety of the conversion engine)
 * Complexity   : O(n)
 * API Status   : Stable
 *
 * Description  : C ABI wrapper exposing the C++ string conversion engine
 *                for C# P/Invoke interoperability.
 *
 * Memory Safety:
 * - Every successful output allocation is transferred to the caller.
 * - Caller MUST release returned allocated strings using freeString().
 * - Memory allocated using malloc() is released using free().
 * - No C++ exceptions cross the C ABI boundary.
 * - Input is constructed using an explicit byte length.
 * - Input is limited to 5 MiB.
 **************************************************************************************************/

/**************************************************************************************************
 * Dependencies
 **************************************************************************************************/

#include "ProcessStringDLL.hpp"
#include "Client.hpp"
#include "ConversionTypeEnum.hpp"
#include "ProcessString.hpp"
#include "StringConversionFactory.hpp"

#include <cstddef>
#include <cstdlib>
#include <cstring>
#include <string>

//==================================================================================================
// Constants
//==================================================================================================

namespace {

constexpr std::size_t MAX_INPUT_SIZE = 5U * 1024U * 1024U;

//==================================================================================================
// Memory Allocation Helpers
//==================================================================================================

/**
 * @brief Allocates and copies a null-terminated C string.
 *
 * @param str Source string.
 * @return Allocated string, or nullptr if allocation fails.
 *
 * Ownership is transferred to the caller.
 */
char* allocateCString(const char* str) noexcept {
    if (str == nullptr) {
        return nullptr;
    }

    const std::size_t length = std::strlen(str);

    char* output = static_cast<char*>(std::malloc(length + 1U));

    if (output == nullptr) {
        return nullptr;
    }

    std::memcpy(output, str, length + 1U);

    return output;
}

/**
 * @brief Creates an allocated error string.
 *
 * @param message Error message.
 * @return Allocated error string, or a static fallback string.
 *
 * The caller must only call freeString() on allocated results.
 * Static fallback strings must not be freed.
 */
const char* safeError(const char* message) noexcept {
    char* error = allocateCString(message);

    if (error != nullptr) {
        return error;
    }

    return "FATAL_ALLOCATION_FAILURE";
}

//==================================================================================================
// Conversion Mapping
//==================================================================================================

/**
 * @brief Maps the public conversion choice to the internal conversion type.
 *
 * @param choice Public conversion choice.
 * @param type Output internal conversion type.
 * @return true if the conversion choice is supported.
 */
bool mapConversionType(
    ConversionChoice choice,
    ConversionType& type) noexcept {

    switch (choice) {

        case ConversionChoice::Alternating:
            type = ConversionType::Alternating;
            return true;

        case ConversionChoice::Capitalize:
            type = ConversionType::Capitalize;
            return true;

        case ConversionChoice::Lower:
            type = ConversionType::Lower;
            return true;

        case ConversionChoice::Upper:
            type = ConversionType::Upper;
            return true;

        case ConversionChoice::Sentence:
            type = ConversionType::Sentence;
            return true;

        case ConversionChoice::Toggle:
            type = ConversionType::Toggle;
            return true;

        case ConversionChoice::Reverse:
            type = ConversionType::Reverse;
            return true;

        case ConversionChoice::RemoveVowels:
            type = ConversionType::RemoveVowels;
            return true;

        case ConversionChoice::RemoveSpaces:
            type = ConversionType::RemoveSpaces;
            return true;

        case ConversionChoice::InvertWords:
            type = ConversionType::InvertWords;
            return true;

        case ConversionChoice::SnakeCase:
            type = ConversionType::SnakeCase;
            return true;

        case ConversionChoice::KebabCase:
            type = ConversionType::KebabCase;
            return true;

        case ConversionChoice::LeetSpeak:
            type = ConversionType::LeetSpeak;
            return true;

        default:
            return false;
    }
}

} // namespace

//==================================================================================================
// Exported C ABI
//==================================================================================================

extern "C" {

/**
 * @brief Converts an input string using the selected conversion strategy.
 *
 * @param input Input character buffer.
 * @param len Input byte length.
 * @param choiceInt Conversion choice identifier.
 * @param traceId Optional tracing identifier.
 *
 * @return Allocated null-terminated output string on success.
 *         Allocated error string on most failure paths.
 *         Static fallback error string if error allocation fails.
 *
 * IMPORTANT:
 * The caller must release allocated return values using freeString().
 * The static fallback string "FATAL_ALLOCATION_FAILURE" must not be freed.
 */
API const char* processStringDLL(
    const char* input,
    int len,
    int choiceInt,
    const char* traceId) {

    try {

        // Validate the input pointer.
        if (input == nullptr) {
            return safeError("ERROR_NULL_INPUT");
        }

        // Validate length before converting to unsigned size_t.
        if (len < 0) {
            return safeError("ERROR_NEGATIVE_INPUT_LENGTH");
        }

        const std::size_t inputLength = static_cast<std::size_t>(len);

        // Enforce the maximum input size.
        if (inputLength > MAX_INPUT_SIZE) {
            return safeError("ERROR_BUFFER_OVERFLOW_LIMIT_5MB");
        }

        // Validate conversion choice.
        if (choiceInt < 0) {
            return safeError("ERROR_NEGATIVE_CONVERSION_CHOICE");
        }

        const ConversionChoice choice =
            static_cast<ConversionChoice>(choiceInt);

        ConversionType type;

        if (!mapConversionType(choice, type)) {
            return safeError("ERROR_INVALID_CONVERSION_CHOICE");
        }

        // Initialize the conversion client.
        Client client;

        if (traceId != nullptr) {
            client.setTraceId(traceId);
        }

        // Configure the conversion strategy.
        client.setStrategy(StringConversionFactory::create(type));

        // Construct the input string using its explicit byte length.
        const std::string inputString(input, inputLength);

        // Execute the conversion.
        ConversionResult result = client.execute(inputString);

        // Retrieve the conversion output.
        const char* rawPtr = result.get_c_str();

        if (rawPtr == nullptr) {
            return safeError("ERROR_ENGINE_RETURNED_NULL");
        }

        // Determine output size.
        const std::size_t resultLength = std::strlen(rawPtr);

        // Allocate output buffer.
        char* output = static_cast<char*>(
            std::malloc(resultLength + 1U)
        );

        if (output == nullptr) {
            return safeError("FATAL_ALLOCATION_FAILURE");
        }

        // Copy output, including null terminator.
        std::memcpy(output, rawPtr, resultLength + 1U);

        // Transfer ownership to the caller.
        return output;

    } catch (const std::bad_alloc&) {

        return safeError("ERROR_MEMORY_ALLOCATION");

    } catch (...) {

        // Never allow C++ exceptions to cross the C ABI boundary.
        return safeError("ERROR_INTERNAL_EXCEPTION");
    }
}

/**
 * @brief Releases memory returned by processStringDLL().
 *
 * @param str Pointer returned by processStringDLL().
 *
 * Safe to call with nullptr.
 *
 * IMPORTANT:
 * Only pass pointers allocated by processStringDLL().
 * Do not pass static fallback error strings or unrelated pointers.
 */
API void freeString(char* str) {
    std::free(str);
}

} // extern "C"
