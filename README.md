# Awzaan Arabic Root Explorer

Continuing on another machine? Start with the [development handoff](docs/HANDOFF.md) for clone, verification, branch, backend, and release status.

Awzaan is a preliminary redesign of the original SwiftUI ArabicRootTranslator app. Learners choose three root letters, explore the available verb forms, read a translation and example, and save a root for later.

The name **Awzaan** comes from أوزان, patterns or measures, reflecting the app's focus on Arabic roots and morphological forms. The visual direction uses warm paper, forest green, large Arabic text, and a small botanical word-family illustration.

## Community translations and expert review

The [community portal](https://lrnzbr.github.io/ArabicRootConjugator/portal/) supports contributor suggestions, confirmed-email expert applications, trusted review and admin onboarding/suspension. Approved translations enter a public database; pending submissions remain private to their contributor and trusted reviewers. The native source includes a Community tab and a durable suggestions inbox. These native review features are signed/exported as version 1.0 (6), but upload needs the existing Apple account refreshed in Xcode; the prior verified upload is 1.0 (5). See the [community beta release](docs/COMMUNITY_BETA_RELEASE.md) for actual release outcomes and tester steps.

The full PDF worker is processing the queued dictionary pages and submits extracted meanings through the same contributor API. It cannot approve or publish them. See [expert review setup and verification](docs/EXPERT_REVIEW.md) for role bootstrapping, persistence, test commands and the remaining production verification. The organizer's confirmed account is required before the first administrator can be activated.

## Local content agent

The [local content agent](docs/CONTENT_AGENT.md) uses your existing Codex sign-in to extract bounded PDF page batches, validate evidence, retain review history and publish offline resources. The first real batch adds six draft roots and twelve meanings: the app now contains **9 roots, 13 lexemes and 19 senses**. Browse all roots in the native app or browser. New content remains pending Arabic review and is included in the uploaded build 1.0 (5).

Metadata supports independently sourced domain, register, region, variety, frequency and future custom dimensions, with nested JSON details. PostgreSQL stores the versioned private catalog in Supabase; vectors remain an optional future semantic index. See the workflow for extraction, review, metadata packages, backups and next tasks.

## Try the preview

From this repository root:

```sh
python3 -m http.server 8766 --bind 127.0.0.1
```

Open [the interactive preview](http://127.0.0.1:8766/prototype/). It supports desktop and phone layouts, scrolling letter wheels, arrow buttons and keyboard controls, root results, verb details, examples, saved roots, and a local voting demonstration. Serve the repository root. The browser reads a generated projection of the canonical dictionary; the checks verify that projection stays current.

Saved roots persist in this browser. Votes reset when a detail panel is opened; nothing is submitted to a server. The browser is a companion for design review, while the iOS app remains SwiftUI.

Type an Arabic root or use the wheels. Typed lookup accepts vowel marks, tatweel, spacing and presentation forms while preserving meaningful consonant distinctions. Open Form I under كتب or علم and expand **Explore conjugation** to compare active past, indicative, subjunctive, jussive and imperative forms across pronouns. Each generated cell is marked unreviewed; stored exceptions and explicit missing cells take precedence.

Flags beside meanings and forms open an issue report. Reports are saved before sending, with an outbox for retry or keeping an unsent report on-device. The friends-beta Supabase project, RLS schema, anonymous authentication, live Data API isolation/quota checks and signed native delivery/relaunch retry are verified. See [feedback beta setup](docs/FEEDBACK_BETA.md).

The native app uses the Awzaan display name, first-run learner onboarding, an in-app support/privacy explanation, an Apple privacy manifest and an export-compliance declaration. CAPTCHA is deferred for the invitation-only beta. Awzaan 1.0 build 5 has been signed, exported and uploaded successfully to App Store Connect; Apple reported processing at upload completion. Build 4 remains the last physical-device-tested version. See the [testing handoff](docs/RELEASE_STOPPING_POINT.md) for the release result and remaining installation/group check. See [learner beta release](docs/BETA_RELEASE.md).

Choose **Imported pilot** in the dataset selector, or open [the pilot preview](http://127.0.0.1:8766/prototype/?dataset=pilot), to explore 6 roots, 8 verbs and 23 draft English senses imported from pinned Wiktionary revisions. Missing paradigms remain visibly unrecorded. The [review worksheet](data/pilot/review.csv), [credits](data/pilot/credits.html) and [import guide](docs/PILOT_IMPORT.md) are included. All pilot content awaits Arabic editorial review; the native app uses the seed plus the separate PDF-derived draft batch.

## Open the iOS app

Open `ArabicRootTranslator/ArabicRootTranslator.xcodeproj` in Xcode and run the `ArabicRootTranslator` scheme on an iOS 16.1 or newer simulator. Signing is not needed for the simulator. If Command Line Tools is the active developer directory, use `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` for build commands; there is no need to change the system setting. The project includes `roots.json` as an app resource.

The new flow is Explore → Root family → Verb detail. Saved roots and Field notes are separate tabs. The older mood, pronoun and translation screens remain in the project as historical scaffolding and are not linked from the new flow.

## Offline dictionary

`ArabicRootTranslator/ArabicRootTranslator/roots.json` is the version 2 canonical source for the SwiftUI app and browser preview. It contains nine roots and thirteen verb entries (nineteen meanings). The original three-root base is preserved in `data/seed/lexicon.json`:

| Root | Family | Included forms |
| --- | --- | --- |
| كتب | Writing | I, III, VIII |
| علم | Knowing and learning | I, II, V |
| قول | Saying | I, with explicit hollow-root forms |

The model separates roots, lexemes, senses, examples, sources and inflection cells. It supports overlapping irregular classes, multiple Form I vowel classes, per-sense citations, source-scoped form availability and explicit lexical overrides. The original entries store past, present and imperative explicitly; PDF drafts retain only the written headword when other cells are unrecorded. The bounded sound Form I provider generates additional inflections only for existing lexemes with explicit vowel classes and a matching lemma. It never invents dictionary meanings from root permutations. Unknown combinations display a missing-entry state; forms without entries are labeled “Not yet reviewed.” Neither state claims that a root or form is linguistically impossible.

All seed meanings and original example sentences await Arabic editorial review. Root-level references are the Quranic Arabic Corpus entries for [كتب](https://corpus.quran.com/qurandictionary.jsp?q=ktb), [علم](https://corpus.quran.com/qurandictionary.jsp?q=Elm), and [قول](https://corpus.quran.com/qurandictionary.jsp?q=qwl). Those links establish root usage, not all modern senses or the original learning sentences. The correspondence and subscription senses also have pinned Wiktionary references recorded in the version 2 document; editorial approval is still pending. A small PDF-derived batch is now included as unreviewed drafts with page citations; see the content agent workflow.

## Design references

Mobbin informed the interaction hierarchy:

- [Monzo value picker](https://mobbin.com/screens/e7154d0b-e606-44a6-8014-ee28b25617e1): a focused selection area with an obvious next action.
- [Speak dictionary detail](https://mobbin.com/screens/6cda687c-0218-4908-9d4c-86fa22cfc242): word, meaning, related content and example organized into readable sections.
- [Vocabulary word detail](https://mobbin.com/screens/935d4833-e999-4cb0-92df-033c996fc00d): clear typographic emphasis on the word and its pronunciation.

The interface, illustration and code in this repository are original. The browser uses DM Sans and Noto Naskh Arabic from Google Fonts with local font fallbacks; SwiftUI uses system fonts.

## Checks and next work

Run `bash scripts/build-ios.sh` for the native simulator build.

Run `bash scripts/check.sh` to validate seed data with the Swift model, parse the Swift sources, check browser JavaScript, and lint the Xcode project.

Run `bash scripts/pilot.sh build` to rebuild the separate dictionary pilot offline from pinned excerpts. The full check suite also runs 20 import tests, validates the pilot and compares both browser projections.

See [sound Form I coverage and limits](docs/MORPHOLOGY.md) for the 597 morphology checks and [the review worksheet](tests/fixtures/sound-form-i-review.csv) for the 136 independent expected forms awaiting Arabic editorial review.

See [dictionary source research](docs/DICTIONARY_SOURCES.md) for the source comparison and [the data model](docs/DATA_MODEL.md) for schema, migration and CLI instructions.

See [the execution plan](docs/EXECUTION_PLAN.md) for the ordered backlog and [the preview verification record](docs/VERIFICATION.md) for checks and limitations. The app builds successfully with the installed Xcode 27.1 through its explicit developer path. Native device-size and accessibility checks are tracked in the verification record.
