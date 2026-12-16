#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
action="${1:-}"
case "$action" in archive|export|upload) ;; *) echo 'Usage: bash scripts/testflight.sh archive|export|upload' >&2; exit 2 ;; esac
if [ "$(git branch --show-current)" != main ] || [ -n "$(git status --porcelain)" ]; then
    echo 'Release from a clean, committed main branch.' >&2; exit 1
fi
if [ -z "${DEVELOPER_DIR:-}" ]; then export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer; fi
release_version="$(python3 - <<'PY'
from pathlib import Path
import re
s=Path('ArabicRootTranslator/ArabicRootTranslator.xcodeproj/project.pbxproj').read_text()
versions=re.findall(r'MARKETING_VERSION = ([0-9.]+);',s)
builds=re.findall(r'CURRENT_PROJECT_VERSION = ([1-9][0-9]*);',s)
assert len(versions)==2 and len(set(versions))==1
assert len(builds)==2 and len(set(builds))==1
print(versions[0]+'-'+builds[0])
PY
)"
release_dir="$PWD/.release-artifacts/$release_version"
archive_path="$release_dir/Awzaan.xcarchive"
mkdir -p "$release_dir"
if [ "$action" = archive ]; then
    git rev-parse HEAD > "$release_dir/source-commit.txt"
    xcodebuild -project ArabicRootTranslator/ArabicRootTranslator.xcodeproj \
        -scheme ArabicRootTranslator -configuration Release -destination 'generic/platform=iOS' \
        -archivePath "$archive_path" -allowProvisioningUpdates archive 2>&1 | tee "$release_dir/archive.log"
else
    python3 - "$archive_path" "$release_version" <<'PY'
from pathlib import Path
import plistlib,sys
p=Path(sys.argv[1])/'Products/Applications/ArabicRootTranslator.app/Info.plist'
d=plistlib.loads(p.read_bytes())
assert d['CFBundleIdentifier']=='dev.lorenzobrown.ArabicRootTranslator'
assert d['CFBundleShortVersionString']+'-'+d['CFBundleVersion']==sys.argv[2], 'Archive does not match checked-in version/build'
assert d.get('ITSAppUsesNonExemptEncryption') is False
PY
    if [ "$action" = export ]; then options=ExportOptions-TestFlight.plist; else options=UploadOptions-TestFlight.plist; fi
    xcodebuild -exportArchive -archivePath "$archive_path" -exportPath "$release_dir/$action" \
        -exportOptionsPlist "config/$options" -allowProvisioningUpdates 2>&1 | tee "$release_dir/$action.log"
fi
