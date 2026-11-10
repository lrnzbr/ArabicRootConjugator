#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
pilot_action="${1:-check}"
if [ "$pilot_action" = fetch ]; then
    python3 scripts/import_wiktionary.py fetch
elif [ "$pilot_action" = check ]; then
    python3 scripts/import_wiktionary.py check
elif [ "$pilot_action" = build ]; then
    pilot_build_dir="$(mktemp -d "${TMPDIR:-/tmp}/juthoor-pilot.XXXXXX")"
    trap 'rm -rf "$pilot_build_dir"' EXIT
    swiftc -module-cache-path "$pilot_build_dir/modules" ArabicRootTranslator/Model.swift ArabicRootTranslator/SoundFormIMorphology.swift ArabicRootTranslator/RootSearch.swift scripts/lexicon-tool.swift -o "$pilot_build_dir/lexicon-tool"
    python3 scripts/import_wiktionary.py build --validator "$pilot_build_dir/lexicon-tool"
else
    echo 'Usage: bash scripts/pilot.sh build|check|fetch' >&2
    exit 1
fi
