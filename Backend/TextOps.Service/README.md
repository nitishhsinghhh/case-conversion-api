# Data Ingestion & Dictionary Management

## Toolchain

| Component | Technology |
|---|---|
| Native Engine | C++23 |
| Managed API | .NET 11 |
| Native Build System | CMake |
| Native Testing | GoogleTest + CTest |
| Managed Testing | xUnit + ASP.NET Core MVC Testing |

## Build and Test Workflows

The platform provides separate orchestration scripts for native and managed components.

### 1. Native Build and Test

Run from the `Backend/TextOps.Service` directory:

```bash
./scripts/orchestrate-native.sh
```

The native orchestration script:

- Detects the host operating system (macOS, Linux, or Windows).
- Configures the C++23 build using CMake.
- Builds the `LexisCore` native library.
- Builds the `LexisApp` CLI application.
- Executes native tests through CTest.
- Verifies the generated native library.

### 2. Managed API Build and Test

Build and validate the managed API:

```bash
./scripts/orchestrate-service.sh
```

To execute only the managed test suite:

```bash
./scripts/run-tests.sh
```

The managed test suite uses xUnit and ASP.NET Core MVC Testing.

### 3. Native Interoperability Validation

To build and verify the native exports used by the managed application:

```bash
./scripts/validate-interop.sh
```

This workflow validates the native interoperability boundary between the .NET API and the C++ engine.

---

## Dictionary Initialization and Lifecycle

Lexis.Core uses a native dictionary-management pipeline to ingest vocabulary data, maintain an in-memory index, and persist dictionary updates.

The persistent dictionary backing store is:

```text
src/Lexis.Core/data/dictionary.txt
```

### 1. Data Acquisition

The initial vocabulary is sourced from an external Wiktionary frequency dataset containing approximately 100,000 words.

Download the dataset into the vocabulary directory:

```bash
curl -L \
  -o vocabulary/dictionary.txt \
  https://gist.githubusercontent.com/h3xx/1976236/raw/wiki-100k.txt
```

**Source dataset:** `vocabulary/dictionary.txt`

**Native persistent store:** `src/Lexis.Core/data/dictionary.txt`

These are distinct paths: the downloaded dataset is the source vocabulary, while the native dictionary file is the persistent backing store.

### 2. Native Dictionary Initialization

The Lexis.Core engine uses the persistent dictionary store to initialize and maintain its native vocabulary index.

**Dictionary configuration**

| Property | Description |
|---|---|
| Engine | Lexis.Core |
| Persistent Store | `src/Lexis.Core/data/dictionary.txt` |
| Initialization | Native dictionary loading and indexing |
| Insertion Method | `SpellChecker::Insert()` |
| Persistence Model | Write-through dictionary updates |

### 3. API-Driven Dictionary Updates

The platform supports adding new words through the managed `TextOps.Api` gateway.

The ingestion flow is:

```text
External Vocabulary / API Request
              |
              v
       TextOps.Api (.NET 11)
              |
              v
       Native Interop Boundary
              |
              v
       Lexis.Core (C++23)
              |
              v
       SpellChecker::Insert()
              |
              v
       In-Memory Dictionary Index
              |
              v
       Persistent Dictionary Store
```

When the API receives a new word, it forwards the request through the native interoperability boundary to Lexis.Core.

`SpellChecker::Insert()` handles the dictionary insertion and write-through persistence logic.

### 4. Dictionary Lifecycle

The dictionary lifecycle consists of:

1. **Acquisition:** Obtain the initial vocabulary from the external dataset.
2. **Initialization:** Load dictionary data into the native Lexis.Core engine.
3. **Indexing:** Maintain the in-memory dictionary index for lookup and suggestions.
4. **Insertion:** Accept new vocabulary through the managed API.
5. **Persistence:** Write dictionary updates to the native persistent store.
6. **Reuse:** Make the updated dictionary available to subsequent spell-checking and suggestion operations.

The result is a persistent, incrementally maintainable native dictionary integrated with the managed API.

### Architecture Characteristics

- **Native execution:** Dictionary operations are implemented in C++23.
- **Managed integration:** The .NET 11 API provides the external application interface.
- **Native interoperability:** A C-style ABI provides the managed-to-native boundary.
- **Dictionary persistence:** `SpellChecker::Insert()` handles write-through updates.
- **Extensibility:** The dictionary can be extended through API-driven ingestion.
