
// SPDX-License-Identifier: Apache-2.0

/*********************************************************************/
/* File              : main.cpp                                     */
/* Author            : Nitish Singh                                  */
/* Created           : 2026-05-20                                    */
/*                                                                   */
/* Copyright         : (c) 2016-2026 Nitish Singh                    */
/* License           : Apache License, Version 2.0                   */
/* License Info      : See LICENSE file in project root              */
/*                                                                   */
/* Module            : Core/Text                                     */
/* Component         : Spell Check Engine Application                */
/* Thread Safety     : No                                            */
/* Complexity        : N/A (Interactive command-line execution)      */
/* API Status        : Internal                                      */
/* Exception Safety  : Basic Guarantee                               */
/*                                                                   */
/* Description       : Provides an interactive command-line          */
/*                     interface for the Lexis SpellChecker.         */
/*                     Handles personal dictionary loading,          */
/*                     Nuspell dictionary initialization,            */
/*                     word validation, and execution control.       */
/*                                                                   */
/* Notes             : None.                                         */
/*                                                                   */
/* Revision History  :                                               */
/* ----------------------------------------------------------------- */
/* Version   Date        Author          Description                 */
/* ----------------------------------------------------------------- */
/* 1.0       2026-05-20  Nitish Singh    Initial implementation      */
/*********************************************************************/

/*********************************************************************/
/* Dependencies                                                      */
/*********************************************************************/

#include "SpellChecker.hpp"

#include <iostream>
#include <limits>
#include <string>

/*********************************************************************/
/* Application Entry Point                                           */
/*********************************************************************/

int main() {
    using namespace Lexis::SpellCheck;

    SpellChecker checker;

    // 1. Load the persistent personal dictionary.
    checker.LoadFromFile();

    // 2. Initialize the main Nuspell dictionary.
    if (!checker.LoadDictionary("/usr/share/hunspell/en_US")) {
        std::cout
            << "Warning: Could not load Nuspell dictionary. "
            << "Suggestions disabled."
            << std::endl;
    }

    std::string input;

    while (true) {
        std::cout << "\nEnter word to spellcheck (or 'exit' to quit): ";
        std::cin >> input;

        // Check the application exit condition.
        if (input == "exit") {
            break;
        }

        // Step A: Evaluate the word using the spell-checking engine.
        SpellResult result = checker.Check(input);

        if (result.isCorrect) {
            std::cout
                << "  [✓] '" << input
                << "' is spelled correctly (Nuspell)."
                << std::endl;
        }

        // Step B: Check the personal dictionary if Nuspell fails.
        else if (checker.Contains(input)) {
            std::cout
                << "  [✓] '" << input
                << "' found in your personal dictionary."
                << std::endl;
        }

        // Step C: Handle words not found in either dictionary.
        else {
            std::cout
                << "  [✗] '" << input
                << "' is misspelled!"
                << std::endl;

            if (!result.suggestions.empty()) {
                std::cout << "  Suggestions: ";

                for (std::size_t i = 0;
                     i < result.suggestions.size() && i < 5;
                     ++i) {
                    std::cout
                        << result.suggestions[i]
                        << (i < 4 ? ", " : "");
                }

                std::cout << std::endl;
            }

            // Ask whether to add the word to the personal dictionary.
            std::cout
                << "  Add '" << input
                << "' to your personal dictionary? (y/n): ";

            char choice;
            std::cin >> choice;

            if (choice == 'y' || choice == 'Y') {
                checker.Insert(input);

                std::cout
                    << "  [+] Saved to Personal Dictionary."
                    << std::endl;
            }

            // Clear the remaining input before the next iteration.
            std::cin.ignore(
                std::numeric_limits<std::streamsize>::max(),
                '\n');
        }
    }

    // Display the application termination message.
    std::cout
        << "\n[Exiting Lexis Engine... All changes saved. Goodbye!]"
        << std::endl;

    return 0;
}
