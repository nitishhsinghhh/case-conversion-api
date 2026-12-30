
// SPDX-License-Identifier: Apache-2.0

/*********************************************************************/
/* File              : CaseConverter.hpp                             */
/* Author            : Nitish Singh                                  */
/* Created           : 2026-05-20                                    */
/*                                                                   */
/* Copyright         : (c) 2016-2026 Nitish Singh                    */
/* License           : Apache License, Version 2.0                   */
/* License Info      : See LICENSE file in project root              */
/*                                                                   */
/* Module            : Core/Text                                     */
/* Component         : Case Conversion                               */
/* Thread Safety     : No (Concurrent reads are safe; trie mutations */
/*                     require synchronization)                      */
/* Complexity        : O(m) for lookup, where m is word length       */
/* API Status        : Stable                                        */
/* Exception Safety  : Basic Guarantee                               */
/*                                                                   */
/* Description       : Provides a unified hybrid case conversion     */
/*                     engine combining an internal character trie   */
/*                     with external Nuspell dictionary modules.     */
/*                                                                   */
/* Notes             : None.                                         */
/*                                                                   */
/* Revision History  :                                               */
/* ----------------------------------------------------------------- */
/* Version   Date        Author          Description                 */
/* ----------------------------------------------------------------- */
/* 1.0       2026-05-20  Nitish Singh    Initial implementation      */
/*********************************************************************/

#ifndef LEXIS_CASE_CONVERTER_HPP
#define LEXIS_CASE_CONVERTER_HPP

/*********************************************************************/
/* Dependencies                                                      */
/*********************************************************************/

#include <memory>
#include <string>
#include <unordered_map>
#include <vector>

#include <nuspell/dictionary.hxx>

namespace Lexis::SpellCheck {

/**
 * @struct SpellResult
 * @brief Represents the result of a spell-checking operation.
 *
 * Contains the validation status and a collection of suggested
 * corrections for the evaluated word.
 */
struct SpellResult {
    bool isCorrect;
    std::vector<std::string> suggestions;
};

/**
 * @struct TrieNode
 * @brief Represents a character node within the internal trie.
 *
 * Maintains character-to-node mappings and tracks whether a node
 * represents the end of a valid word.
 */
struct TrieNode {
    std::unordered_map<char, std::shared_ptr<TrieNode>> children;
    bool isEndOfWord = false;
};

/**
 * @class SpellChecker
 * @brief Provides a unified spell-checking engine using internal trie
 *        structures and external Nuspell dictionary instances.
 *
 * Supports local dictionary insertion, word validation, dictionary
 * initialization, and spell-checking operations.
 */
class SpellChecker {
public:
    /**
     * @brief Constructs a new SpellChecker instance.
     *
     * Initializes the internal spell-checking context.
     */
    SpellChecker();

    /**
     * @brief Inserts a word into the internal character trie.
     *
     * @param word Word to insert into the trie.
     */
    void Insert(const std::string& word);

    /**
     * @brief Checks whether a word exists in the internal character trie.
     *
     * @param word Word to search for.
     *
     * @return true if the word exists; false otherwise.
     */
    bool Contains(const std::string& word) const;

    /**
     * @brief Loads the sample dictionary into the internal trie.
     *
     * Populates the trie with predefined dictionary entries.
     */
    void LoadSampleDictionary();

    /**
     * @brief Loads and initializes an external Nuspell dictionary.
     *
     * @param path Path to the dictionary configuration or descriptor.
     *
     * @return true if the dictionary is initialized successfully;
     *         false otherwise.
     */
    bool LoadDictionary(const std::string& path);

    /**
     * @brief Evaluates a word using the available spell-checking engines.
     *
     * Performs word validation and returns the corresponding correction
     * suggestions when applicable.
     *
     * @param word Word to evaluate.
     *
     * @return SpellResult containing the validation status and
     *         suggested corrections.
     */
    SpellResult Check(const std::string& word) const;

private:
    std::shared_ptr<TrieNode> root;
    ///< Root pointer representing the internal character trie.

    std::unique_ptr<nuspell::Dictionary> m_dict;
    ///< Manages the external Nuspell dictionary instance.
};

} // namespace Lexis::SpellCheck

#endif // LEXIS_CASE_CONVERTER_HPP
