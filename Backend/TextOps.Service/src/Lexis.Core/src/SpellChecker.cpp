
// SPDX-License-Identifier: Apache-2.0

/*********************************************************************/
/* File              : LexisSpellChecker.cpp                         */
/* Author            : Nitish Singh                                  */
/* Created           : 2026-05-20                                    */
/*                                                                   */
/* Copyright         : (c) 2016-2026 Nitish Singh                    */
/* License           : Apache License, Version 2.0                   */
/* License Info      : See LICENSE file in project root              */
/*                                                                   */
/* Module            : Core/Text                                     */
/* Component         : Spell Check Engine                            */
/* Thread Safety     : No (Concurrent reads are safe; trie mutations */
/*                     require synchronization)                      */
/* Complexity        : O(m) for lookup and insertion, where m is     */
/*                     word length                                   */
/* API Status        : Stable                                        */
/* Exception Safety  : Basic Guarantee                               */
/*                                                                   */
/* Description       : Implements a hybrid spell-checking engine    */
/*                     combining an internal case-insensitive trie  */
/*                     with the native Nuspell dictionary backend.   */
/*                                                                   */
/* Notes             : Uses compile-time DICTIONARY_PATH definitions */
/*                     for personal dictionary persistence.          */
/*                                                                   */
/* Revision History  :                                               */
/* ----------------------------------------------------------------- */
/* Version   Date        Author          Description                 */
/* ----------------------------------------------------------------- */
/* 1.0       2026-05-20  Nitish Singh    Initial implementation      */
/* 1.1       2026-06-01  Nitish Singh    Added hybrid Trie-Nuspell    */
/*                                       priority logic.              */
/*********************************************************************/

/*********************************************************************/
/* Dependencies                                                      */
/*********************************************************************/

#include "SpellChecker.hpp"

#include <algorithm>
#include <cctype>
#include <filesystem>
#include <fstream>

namespace Lexis::SpellCheck {

/*********************************************************************/
/* Construction and Initialization                                   */
/*********************************************************************/

/**
 * @brief Constructs a new SpellChecker instance.
 *
 * Initializes the root node of the internal character trie and
 * initializes the optional Nuspell dictionary pointer.
 */
SpellChecker::SpellChecker()
    : root(std::make_shared<TrieNode>())
#ifdef LEXIS_USE_NUSPELL
    , m_dict(nullptr)
#endif
{
}

/*********************************************************************/
/* Personal Dictionary Operations                                    */
/*********************************************************************/

/**
 * @brief Inserts a word into the internal character trie.
 *
 * Normalizes the input word to lowercase, inserts its character
 * sequence into the trie, and persists newly inserted words to
 * the configured personal dictionary file.
 *
 * @param word Word to insert into the personal dictionary.
 */
void SpellChecker::Insert(const std::string& word) {
    std::string normalized = word;

    std::transform(
        normalized.begin(),
        normalized.end(),
        normalized.begin(),
        ::tolower);

    auto curr = root;

    for (char ch : normalized) {
        if (curr->children.find(ch) == curr->children.end()) {
            curr->children[ch] = std::make_shared<TrieNode>();
        }

        curr = curr->children[ch];
    }

    if (!curr->isEndOfWord) {
        curr->isEndOfWord = true;

        std::ofstream outfile(DICTIONARY_PATH, std::ios_base::app);

        if (outfile.is_open()) {
            outfile << normalized << '\n';
        }
    }
}

/**
 * @brief Checks whether a word exists in the internal character trie.
 *
 * Normalizes the input word before traversing the trie and checking
 * the terminal word marker.
 *
 * @param word Word to search for.
 *
 * @return true if the word exists; false otherwise.
 */
bool SpellChecker::Contains(const std::string& word) const {
    if (word.empty()) {
        return false;
    }

    std::string normalized = word;

    std::transform(
        normalized.begin(),
        normalized.end(),
        normalized.begin(),
        ::tolower);

    auto curr = root;

    for (char ch : normalized) {
        if (curr->children.find(ch) == curr->children.end()) {
            return false;
        }

        curr = curr->children[ch];
    }

    return curr->isEndOfWord;
}

/**
 * @brief Loads personal dictionary entries from persistent storage.
 *
 * Reads whitespace-separated words from the configured dictionary
 * file and populates the internal character trie.
 */
void SpellChecker::LoadFromFile() {
    std::ifstream infile(DICTIONARY_PATH);

    std::string word;

    while (infile >> word) {
        auto curr = root;

        for (char ch : word) {
            if (curr->children.find(ch) == curr->children.end()) {
                curr->children[ch] = std::make_shared<TrieNode>();
            }

            curr = curr->children[ch];
        }

        curr->isEndOfWord = true;
    }
}

/**
 * @brief Loads the predefined sample vocabulary into the trie.
 *
 * Inserts the baseline sample words into the internal dictionary.
 */
void SpellChecker::LoadSampleDictionary() {
    for (const auto& word : {"apple", "native"}) {
        Insert(word);
    }
}

/*********************************************************************/
/* External Dictionary Integration                                   */
/*********************************************************************/

/**
 * @brief Loads and initializes an external dictionary.
 *
 * When Nuspell support is enabled, initializes the native dictionary
 * from the supplied path.
 *
 * Without Nuspell support, validates the supplied filesystem path
 * and loads the personal dictionary from persistent storage.
 *
 * @param path Filesystem path to the external dictionary assets.
 *
 * @return true if dictionary initialization succeeds; false otherwise.
 */
bool SpellChecker::LoadDictionary(const std::string& path) {
#ifdef LEXIS_USE_NUSPELL
    try {
        auto dictObj = nuspell::Dictionary::load_from_path(path);

        m_dict =
            std::make_unique<nuspell::Dictionary>(std::move(dictObj));

        return m_dict != nullptr;
    } catch (...) {
        return false;
    }
#else
    (void)path;

    if (path.empty() || !std::filesystem::exists(path)) {
        return false;
    }

    LoadFromFile();

    return true;
#endif
}

/*********************************************************************/
/* Spell Checking and Suggestion Generation                          */
/*********************************************************************/

/**
 * @brief Evaluates a word using the available dictionary engines.
 *
 * Performs a fast lookup against the internal trie first.
 * If the word is not found locally, delegates validation and
 * suggestion generation to the Nuspell dictionary when enabled.
 *
 * @param word Word to evaluate.
 *
 * @return SpellResult containing the validation status and
 *         suggested corrections.
 */
SpellResult SpellChecker::Check(const std::string& word) const {
    SpellResult result{false, {}};

    // Tier 1: Perform a fast lookup against the internal trie.
    if (Contains(word)) {
        result.isCorrect = true;
        return result;
    }

    // Tier 2: Fall back to the external Nuspell dictionary.
#ifdef LEXIS_USE_NUSPELL
    if (m_dict) {
        result.isCorrect = m_dict->spell(word);

        if (!result.isCorrect) {
            m_dict->suggest(word, result.suggestions);
        }
    }
#endif

    return result;
}

} // namespace Lexis::SpellCheck
