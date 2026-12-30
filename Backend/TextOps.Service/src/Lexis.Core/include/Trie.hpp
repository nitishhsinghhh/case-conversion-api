
// SPDX-License-Identifier: Apache-2.0

/*********************************************************************/
/* File              : Trie.hpp                                      */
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
/* Description       : Provides a lightweight trie-based dictionary  */
/*                     structure for standalone word lookups and    */
/*                     validation operations.                        */
/*                                                                   */
/* Notes             : Lightweight implementation without external   */
/*                     dictionary backends or dynamic dependencies.  */
/*                                                                   */
/* Revision History  :                                               */
/* ----------------------------------------------------------------- */
/* Version   Date        Author          Description                 */
/* ----------------------------------------------------------------- */
/* 1.0       2026-05-20  Nitish Singh    Initial implementation      */
/*********************************************************************/

#ifndef LEXIS_TRIE_HPP
#define LEXIS_TRIE_HPP

/*********************************************************************/
/* Dependencies                                                      */
/*********************************************************************/

#include <memory>
#include <string>
#include <unordered_map>
#include <vector>

namespace Lexis::SpellCheck {

/**
 * @struct TrieNode
 * @brief Represents a character node within the internal trie.
 *
 * Maintains character-to-node mappings and tracks whether a node
 * represents the end of a valid dictionary word.
 */
struct TrieNode {
    std::unordered_map<char, std::shared_ptr<TrieNode>> children;
    bool isEndOfWord = false;
};

/**
 * @class SpellChecker
 * @brief Provides lightweight word insertion and lookup operations
 *        using an internal character-based prefix tree.
 *
 * Supports dictionary population, word insertion, and word validation
 * without relying on external linguistic dictionary backends.
 */
class SpellChecker {
private:
    std::shared_ptr<TrieNode> root;
    ///< Root pointer representing the internal character trie.

public:
    /**
     * @brief Constructs a new SpellChecker instance.
     *
     * Initializes the internal trie structure.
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
     * @brief Loads the predefined sample vocabulary into the internal trie.
     *
     * Populates the trie with baseline dictionary entries.
     */
    void LoadSampleDictionary();
};

} // namespace Lexis::SpellCheck

#endif // LEXIS_TRIE_HPP
