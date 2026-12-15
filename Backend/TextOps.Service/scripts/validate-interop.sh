#!/usr/bin/env bash

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SERVICE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
API_PROJECT="$SERVICE_ROOT/src/TextOps.Api/TextOps.Api.csproj"
CPP_ROOT="$SERVICE_ROOT/src/Lexis.Core"

RED='\033[0;31m'; GREEN='\033[0;32m'; BLUE='\033[0;34m'; NC='\033[0m'
timestamp() { date +"%Y-%m-%d %H:%M:%S"; }
log_info() { printf "${BLUE}[%s] [INFO]${NC} %s\n" "$(timestamp)" "$1"; }
log_success() { printf "${GREEN}[%s] [SUCCESS]${NC} %s\n" "$(timestamp)" "$1"; }
log_error() { printf "${RED}[%s] [ERROR]${NC} %s\n" "$(timestamp)" "$1" >&2; }

dotnet build "$API_PROJECT" --configuration Release

case "$(uname -s)" in
    Darwin*) MATRIX_DIR="macos-latest"; LIB_EXT="dylib";;
    Linux*) MATRIX_DIR="ubuntu-latest"; LIB_EXT="so";;
    MINGW*|MSYS*|CYGWIN*) MATRIX_DIR="windows-latest"; LIB_EXT="dll";;
    *) log_error "Unsupported host: $(uname -s)"; exit 1;;
esac

BUILD_DIR="$CPP_ROOT/build/$MATRIX_DIR"
LIBRARY="$BUILD_DIR/libLexisCore.$LIB_EXT"

if [[ "$MATRIX_DIR" == "windows-latest" ]]; then
    LIBRARY="$(find "$BUILD_DIR" -name "LexisCore.dll" -print -quit)"
else
    LIBRARY="$(find "$BUILD_DIR" -name "libLexisCore.$LIB_EXT" -print -quit)"
fi

if [[ -z "${LIBRARY:-}" || ! -f "$LIBRARY" ]]; then
    log_error "LexisCore native artifact not found."
    exit 1
fi

if [[ "$MATRIX_DIR" == "windows-latest" ]]; then
    if command -v dumpbin >/dev/null 2>&1; then
        dumpbin /exports "$LIBRARY" | grep -E 'createSpellChecker|freeSpellChecker|checkWordABI|freeSuggestionsBuffer'
    fi
elif [[ "$MATRIX_DIR" == "linux-latest" || "$MATRIX_DIR" == "ubuntu-latest" ]]; then
    nm -D "$LIBRARY" | grep -E 'createSpellChecker|freeSpellChecker|checkWordABI|freeSuggestionsBuffer'
else
    nm -gU "$LIBRARY" | grep -E 'createSpellChecker|freeSpellChecker|checkWordABI|freeSuggestionsBuffer'
fi

log_success "TextOps native interop validation passed."
