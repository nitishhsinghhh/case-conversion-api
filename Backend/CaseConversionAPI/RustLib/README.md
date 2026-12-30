# Rust Conversion Engine

The Rust implementation of the Case Conversion API. A modular, memory-safe, and high-performance text-processing library designed for reliable string transformations and native interoperability.

## Architectural Principles

**Modular Conversion Logic:** Uses the Strategy Pattern to isolate individual conversion algorithms, with Factory and Dispatcher components responsible for conversion selection and execution.

**Memory Safety:** Leverages Rust's ownership model, borrowing rules, and type safety to minimize memory-management errors and eliminate common classes of memory vulnerabilities.

**Binary Compatibility:** Exposes a C-compatible Foreign Function Interface (FFI) to allow external runtimes, including .NET, to consume the Rust library through a stable interoperability boundary.

**Performance & Complexity:** Uses efficient string-processing implementations designed for linear-time processing where applicable. Actual complexity depends on the individual conversion strategy and its allocation requirements.

**Extensibility:** Provides a structured strategy architecture that makes it easier to introduce new conversion operations without modifying the entire conversion pipeline.

## Operational Setup

### Prerequisites

- Rust toolchain (rustc and Cargo)
- macOS, Linux, or Windows environment
- C-compatible FFI support for native interoperability

### Production Build Sequence

From the RustLib directory:

```bash
cargo build --release
```

### Development Build

```bash
cargo build
```

### Formatting and Linting

```bash
cargo fmt --all -- --check

cargo clippy --all-targets --all-features -- -D warnings
```

## Quality Assurance

The Rust engine includes integration tests covering conversion correctness, edge cases, invalid inputs, FFI behavior, and repeated invocation scenarios.

Run the complete test suite:

```bash
cargo test -- --nocapture
```

Run tests with output and backtraces:

```bash
RUST_BACKTRACE=1 cargo test -- --nocapture
```

### Validation

The current implementation includes 23 integration tests covering:

- Empty and single-character inputs
- Uppercase and lowercase conversions
- Alternating and toggle case
- Reverse and sentence case
- Snake case and kebab case
- Special characters
- Large input handling
- Invalid conversion choices
- Null input handling
- Safe memory cleanup
- Multiple consecutive calls

## Project Structure

```text
RustLib/
├── Cargo.toml
├── Cargo.lock
├── .gitignore
│
├── Scripts/
│   └── build_and_test.sh
│
├── src/
│   ├── client.rs
│   ├── conversion_type.rs
│   ├── cpp_adapter.rs
│   ├── dispatcher.rs
│   ├── factory.rs
│   ├── ffi.rs
│   ├── lib.rs
│   ├── rust_logic.rs
│   │
│   └── strategies/
│       ├── alternating.rs
│       ├── capitalize.rs
│       ├── invert_words.rs
│       ├── kebab_case.rs
│       ├── leetspeak.rs
│       ├── lowercase.rs
│       ├── remove_spaces.rs
│       ├── remove_vowels.rs
│       ├── reverse.rs
│       ├── sentence_case.rs
│       ├── snake_case.rs
│       ├── toggle_case.rs
│       └── uppercase.rs
│
└── tests/
    └── integration_tests.rs
```

## Architecture

The Rust implementation follows a modular architecture using:

- **Strategy Pattern:** Encapsulates individual text-conversion algorithms.
- **Factory Pattern:** Provides a centralized mechanism for creating or selecting conversion strategies.
- **Dispatcher:** Routes conversion requests to the appropriate strategy.
- **Client Layer:** Coordinates conversion operations.
- **FFI Layer:** Exposes C-compatible functions for external runtime interoperability.
- **C++ Adapter:** Provides an adapter boundary for C++ interoperability.

### Processing Flow

```text
External Consumer
       |
       v
   FFI Boundary
       |
       v
   Rust Client
       |
       v
   Dispatcher
       |
       v
    Factory
       |
       v
 Conversion Strategy
       |
       v
  Converted Result
       |
       v
   FFI Response
```

## Supported Conversions

| ID | Conversion |
|---:|---|
| 1 | Alternating |
| 2 | Capitalize |
| 3 | Lowercase |
| 4 | Uppercase |
| 5 | Sentence Case |
| 6 | Toggle Case |
| 7 | Reverse |
| 8 | Remove Vowels |
| 9 | Remove Spaces |
| 10 | Invert Words |
| 11 | Snake Case |
| 12 | Kebab Case |
| 13 | LeetSpeak |

## Native Interoperability

The Rust library is configured to generate both Rust and C-compatible library artifacts.

The Cargo configuration uses:

```toml
[lib]
crate-type = ["rlib", "cdylib"]
```

This produces:

- `rlib`: Rust library artifact for Rust consumers.
- `cdylib`: Dynamic library suitable for consumption through a C-compatible ABI.

### Generated Library Artifacts

| Platform | Artifact |
|---|---|
| macOS | `librust_lib.dylib` |
| Linux | `librust_lib.so` |
| Windows | `rust_lib.dll` |

The FFI boundary enables external applications to invoke Rust conversion functionality without directly depending on Rust-specific data structures.

Managed callers must follow the FFI function's declared string encoding, pointer ownership, and memory-release contract.

## Build and Test Automation

A build orchestration script is provided to automate the Rust development, validation, release compilation, and deployment workflow.

**Script Location**

```text
Backend/CaseConversionAPI/RustLib/Scripts/build_and_test.sh
```

### Automated Build Pipeline

The script performs the following six stages:

| Stage | Operation | Description |
|---|---|---|
| 1 | Formatting | Formats Rust source using `cargo fmt --all`. |
| 2 | Static Analysis | Runs Clippy with warnings treated as errors. |
| 3 | Testing | Executes unit and integration tests. |
| 4 | Release Build | Generates optimized release library artifacts. |
| 5 | Artifact Verification | Lists generated release artifacts and their sizes. |
| 6 | Deployment | Copies the platform-specific library into the .NET output directory. |

### Running the Script

Execute from the `Scripts` directory:

```bash
cd Backend/CaseConversionAPI/RustLib/Scripts

chmod +x build_and_test.sh

./build_and_test.sh
```

### Deployment Configuration

The script uses the following destination:

```bash
DEST_PATH="../../DotNetAPI/bin/Release/net11.0"
```

It creates a dedicated `rust` subdirectory and deploys the appropriate shared library based on the detected operating system.

**Platform-specific artifacts:**

| Platform | Generated Artifact | Deployment Location |
|---|---|---|
| macOS | `librust_lib.dylib` | `rust/librust_lib.dylib` |
| Linux | `librust_lib.so` | `rust/librust_lib.so` |
| Windows | `rust_lib.dll` | `rust/rust_lib.dll` |

The .NET release output directory must exist before deployment. The script creates the nested `rust` directory automatically.

### Automation Characteristics

- Stops execution immediately when a command fails.
- Integrates formatting, static analysis, testing, and release compilation.
- Supports platform-specific shared library deployment.
- Uses optimized Cargo release builds.
- Suitable for local development and future GitHub Actions integration.

**Note:** The script currently uses `cargo fmt --all`, which formats source files rather than performing a check-only operation. For CI validation without modifying files, use `cargo fmt --all -- --check`.

## Design Goals

- Memory-safe conversion implementation.
- Modular and reusable conversion strategies.
- C-compatible interoperability.
- Separation of conversion logic and execution.
- Automated formatting, linting, and testing.
- Optimized release builds.
- Cross-platform library generation.
- Extensible architecture for future conversion operations.

## Future Enhancements

- End-to-end Rust/.NET interoperability testing.
- Runtime engine selection between C++, Rust, and .NET.
- Unicode-aware conversion improvements.
- Performance benchmarking against the C++ implementation.
- Parallel processing for suitable workloads.
- Expanded property-based and fuzz testing.
- Improved cross-platform CI/CD automation.

---

## Running Tests Manually

From the RustLib directory:

```bash
# Run all integration tests
cargo test -- --nocapture

# Run static analysis
cargo clippy --all-targets --all-features -- -D warnings

# Verify formatting
cargo fmt --all -- --check

# Generate optimized release artifacts
cargo build --release
```

## Git Setup and Build Artifacts

Cargo generates a `target/` directory containing build artifacts. This directory should not be committed.

The RustLib `.gitignore` includes:

```gitignore
/target/
```

`Cargo.lock` is tracked to preserve reproducible dependency resolution.

## Rust Engine Component

The Rust implementation provides an independent conversion engine with a clearly separated execution pipeline and native interoperability layer.

Its modular design establishes a foundation for integrating Rust into the broader multi-engine Case Conversion API while keeping conversion algorithms independent of the consuming application.

---
