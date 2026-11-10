# Development handoff

This repository uses `master` as its only branch. The app, browser preview, pilot data, feedback backend schema, tests, and documentation are committed together there. There are no separate feature branches to fetch or merge as of November 10, 2026.

## Resume on another Mac

```sh
git clone https://github.com/lrnzbr/ArabicRootConjugator.git
cd ArabicRootConjugator
git switch master
bash scripts/check.sh
bash scripts/build-ios.sh
```

Both commands passed on November 10, 2026. The simulator build used the installed Xcode and compiled for arm64 and x86_64.

Open `ArabicRootTranslator/ArabicRootTranslator.xcodeproj` in Xcode and run the `ArabicRootTranslator` scheme. The simulator target is iOS 16.1 or later. The build script selects `/Applications/Xcode.app/Contents/Developer` when Xcode is installed. `scripts/check.sh` also needs Swift, Node.js, Python 3, `plutil`, `sips`, and `rg` (ripgrep). For the browser preview, run `python3 -m http.server 8766 --bind 127.0.0.1` in the repository root and open `http://127.0.0.1:8766/prototype/`.

## What is here

- The SwiftUI Awzaan app, version 2 seed dictionary, typed root search, bounded sound Form I conjugation, bookmarks, onboarding, support/privacy view, and feedback reporting with an offline outbox.
- A browser companion under `prototype/`, with seed and separate Wiktionary pilot datasets. The pilot's pinned excerpts, attribution, license, review worksheets, and reproducible importer are under `data/pilot/` and `scripts/`.
- Supabase feedback schema in `backend/schema.sql` and the public project URL/publishable key in `config/feedback-config.json`. The publishable key is intentionally client-side; service-role keys and user tokens are not in the repository. Backend project state, Apple signing identities, App Store Connect access, and tester settings live in their respective services/accounts and are not transferred by Git.
- Local checks in `scripts/check.sh`, simulator compilation in `scripts/build-ios.sh`, feedback policy checks in `scripts/check-feedback-db.sh`, and release notes in `docs/BETA_RELEASE.md`.

## Current state and next work

The last documented release operation was the successful upload and processing of Awzaan 1.0 build 3 on October 26, 2026; it was then **Ready to Submit** in TestFlight. Confirm its current App Store Connect status before inviting testers. The next release work is tester setup and the physical-device/TestFlight matrix in [BETA_RELEASE.md](BETA_RELEASE.md). Keep the signed build and signing settings under the same Apple team and bundle identifier.

The seed and pilot meanings and generated conjugations still need Arabic editorial review. The 136-form morphology worksheet and 23 imported pilot meanings are under `tests/fixtures/` and `data/pilot/`. Complete VoiceOver, Dynamic Type, larger iPhone and iPad checks. The plan for broader dictionary content, irregular morphology, and moderated proposals/voting is in [EXECUTION_PLAN.md](EXECUTION_PLAN.md). [VERIFICATION.md](VERIFICATION.md) records the last local and hosted checks; [FEEDBACK_BETA.md](FEEDBACK_BETA.md) covers the connected Supabase project.

The prototype's local votes are a demonstration only. The native app still uses the seed dataset; the Wiktionary pilot is available only in the browser. Do not treat imported or generated forms as editorially approved.
