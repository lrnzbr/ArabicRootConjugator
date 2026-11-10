#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
lexicon_build_dir="$(mktemp -d "${TMPDIR:-/tmp}/juthoor-import.XXXXXX")"
trap 'rm -rf "$lexicon_build_dir"' EXIT
swiftc -module-cache-path "$lexicon_build_dir/modules" ArabicRootTranslator/Model.swift ArabicRootTranslator/SoundFormIMorphology.swift ArabicRootTranslator/RootSearch.swift scripts/lexicon-tool.swift -o "$lexicon_build_dir/lexicon-tool"
"$lexicon_build_dir/lexicon-tool" "$@"
