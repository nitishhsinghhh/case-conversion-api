
// SPDX-License-Identifier: Apache-2.0

/*********************************************************************/
/* File              : LexisSpellCheckDLL.cpp                        */
/* Author            : Nitish Singh                                  */
/* Created           : 2026-05-25                                    */
/*                                                                   */
/* Copyright         : (c) 2016-2026 Nitish Singh                    */
/* License           : Apache License, Version 2.0                   */
/* License Info      : See LICENSE file in project root              */
/*                                                                   */
/* Module            : Core/Interop                                  */
/* Component         : Spell Check Engine Boundary                   */
/* Thread Safety     : No (External synchronization required when    */
/*                     sharing instances across threads)             */
/* Complexity        : Depends on underlying dictionary and trie     */
/*                     lookup and mutation operations.               */
/* API Status        : Stable                                        */
/* Exception Safety  : Strong Guarantee (Exception guards at ABI     */
/*                     boundaries)                                   */
/*                                                                   */
/* Description       : Implements the exported native DLL interface  */
/*                     for SpellChecker lifecycle management,        */
/*                     dictionary operations, word validation,      */
/*                     suggestion serialization, and unmanaged      */
/*                     memory management.                            */
/*********************************************************************/

/*********************************************************************/
/* Dependencies                                                      */
/*********************************************************************/

#include "LexisSpellCheckDLL.hpp"
#include "SpellChecker.hpp"

#include <algorithm>
#include <cstdlib>
#include <cstring>
#include <sstream>
#include <string>

/*********************************************************************/
/* Internal Configuration                                            */
/*********************************************************************/

namespace {

constexpr std::size_t MAX_WORD_LEN = 1024;

/*********************************************************************/
/* Internal Helpers                                                  */
/*********************************************************************/

/**
 * @brief Copies a string into a newly allocated unmanaged buffer.
 *
 * Allocates sufficient memory for the string and its null terminator,
 * then copies the string contents into the allocated buffer.
 *
 * @param str Source string to copy.
 *
 * @return Pointer to the allocated null-terminated buffer;
 *         nullptr if allocation fails.
 *
 * @note The returned buffer must be released using std::free()
 *       through the exported freeSuggestionsBuffer() function.
 */
char* copyToMallocatedBuffer(const std::string& str) {
    char* output = static_cast<char*>(std::malloc(str.size() + 1));

    if (!output) {
        return nullptr;
    }

    std::memcpy(output, str.c_str(), str.size() + 1);

    return output;
}

} // namespace

/*********************************************************************/
/* Exported DLL Implementation                                       */
/*********************************************************************/

extern "C" {

/**
 * @brief Creates a new native SpellChecker instance.
 *
 * Allocates and initializes the underlying SpellChecker object.
 *
 * @return Opaque handle to the allocated instance;
 *         nullptr if initialization fails.
 */
SPELL_API SpellCheckerHandle createSpellChecker() {
    try {
        auto instance = new Lexis::SpellCheck::SpellChecker();

        return reinterpret_cast<SpellCheckerHandle>(instance);
    } catch (...) {
        return nullptr;
    }
}

/**
 * @brief Destroys an existing SpellChecker instance.
 *
 * Releases the native execution context and its associated resources.
 *
 * @param handle Handle to the SpellChecker instance.
 */
SPELL_API void freeSpellChecker(SpellCheckerHandle handle) {
    if (handle) {
        auto instance =
            reinterpret_cast<Lexis::SpellCheck::SpellChecker*>(handle);

        delete instance;
    }
}

/**
 * @brief Loads the primary external Nuspell dictionary.
 *
 * Initializes the dictionary configuration using the supplied path.
 *
 * @param handle Active SpellChecker context handle.
 * @param path   Filesystem path to the dictionary descriptor.
 *
 * @return 1 if dictionary initialization succeeds; 0 otherwise.
 */
SPELL_API int loadMainDictionary(
    SpellCheckerHandle handle,
    const char* path) {

    if (!handle || !path) {
        return 0;
    }

    try {
        auto instance =
            reinterpret_cast<Lexis::SpellCheck::SpellChecker*>(handle);

        return instance->LoadDictionary(path) ? 1 : 0;
    } catch (...) {
        return 0;
    }
}

/**
 * @brief Loads personal dictionary entries from persistent storage.
 *
 * Populates the internal personal dictionary trie using the configured
 * dictionary data file.
 *
 * @param handle Active SpellChecker context handle.
 */
SPELL_API void loadPersonalDictionary(SpellCheckerHandle handle) {
    if (!handle) {
        return;
    }

    try {
        auto instance =
            reinterpret_cast<Lexis::SpellCheck::SpellChecker*>(handle);

        instance->LoadFromFile();
    } catch (...) {
    }
}

/**
 * @brief Inserts a word into the personal dictionary.
 *
 * Validates the input length before forwarding the word to the
 * underlying SpellChecker implementation.
 *
 * @param handle Active SpellChecker context handle.
 * @param word   Null-terminated word to insert.
 */
SPELL_API void insertPersonalWord(
    SpellCheckerHandle handle,
    const char* word) {

    if (!handle || !word) {
        return;
    }

    if (std::strlen(word) > MAX_WORD_LEN) {
        return;
    }

    try {
        auto instance =
            reinterpret_cast<Lexis::SpellCheck::SpellChecker*>(handle);

        instance->Insert(std::string(word));
    } catch (...) {
    }
}

/**
 * @brief Validates a word and serializes correction suggestions.
 *
 * Evaluates the input against the primary dictionary and personal
 * dictionary trie. If the word is misspelled, up to five suggestions
 * are serialized into an unmanaged character buffer.
 *
 * Suggestions are separated using the '|' delimiter.
 *
 * @param handle         Active SpellChecker context handle.
 * @param word           Null-terminated input word.
 * @param outSuggestions Output pointer receiving the serialized
 *                       suggestions buffer address.
 *
 * @return Validation status:
 *          1  - Word is valid.
 *          0  - Word is misspelled; suggestions are available
 *               when provided by the dictionary.
 *         -1  - Invalid parameters, allocation failure, or
 *               an exception occurred.
 *
 * @note The returned suggestions buffer must be released using
 *       freeSuggestionsBuffer().
 */
SPELL_API int checkWordABI(
    SpellCheckerHandle handle,
    const char* word,
    const char** outSuggestions) {

    if (!handle || !word || !outSuggestions) {
        return -1;
    }

    const std::size_t word_len = std::strlen(word);

    if (word_len == 0 || word_len > MAX_WORD_LEN) {
        return -1;
    }

    try {
        auto instance =
            reinterpret_cast<Lexis::SpellCheck::SpellChecker*>(handle);

        std::string search_word(word);

        // Tier 1: Validate against the primary Nuspell dictionary.
        Lexis::SpellCheck::SpellResult result =
            instance->Check(search_word);

        if (result.isCorrect) {
            *outSuggestions = nullptr;
            return 1;
        }

        // Tier 2: Check the auxiliary personal dictionary trie.
        if (instance->Contains(search_word)) {
            *outSuggestions = nullptr;
            return 1;
        }

        // Tier 3: Serialize suggestions for the managed interop layer.
        if (result.suggestions.empty()) {
            *outSuggestions = nullptr;
        } else {
            std::stringstream ss;

            const std::size_t max_items =
                std::min(result.suggestions.size(), std::size_t{5});

            for (std::size_t i = 0; i < max_items; ++i) {
                ss << result.suggestions[i];

                if (i + 1 < max_items) {
                    // Delimiter used by managed String.Split operations.
                    ss << "|";
                }
            }

            *outSuggestions = copyToMallocatedBuffer(ss.str());

            if (!*outSuggestions) {
                return -1;
            }
        }

        return 0;
    } catch (...) {
        return -1;
    }
}

/**
 * @brief Releases an unmanaged suggestions buffer.
 *
 * Frees memory previously allocated by checkWordABI().
 *
 * @param str Pointer to the suggestions buffer.
 */
SPELL_API void freeSuggestionsBuffer(char* str) {
    if (str) {
        std::free(str);
    }
}

} // extern "C"
