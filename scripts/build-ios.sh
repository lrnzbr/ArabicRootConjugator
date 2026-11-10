#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [ -z "${DEVELOPER_DIR:-}" ] && [ -d /Applications/Xcode.app/Contents/Developer ]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
xcodebuild -project ArabicRootTranslator/ArabicRootTranslator.xcodeproj \
    -scheme ArabicRootTranslator -sdk iphonesimulator -configuration Debug \
    -destination 'generic/platform=iOS Simulator' \
    -derivedDataPath "${JUTHOOR_DERIVED_DATA:-/tmp/juthoor-derived-data}" \
    CODE_SIGNING_ALLOWED=NO build
