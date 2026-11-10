# Awzaan Preview Verification

The browser companion was exercised at 1280 by 720, 390 by 844 and 320 by 740 pixels. The Swift model was compiled and executed against the shared JSON data. The native app now builds with Xcode 27.1 for both simulator architectures and has been exercised on an iPhone 17e running iOS 27.0.

## Automated checks

`bash scripts/check.sh` passes:

- Compile and run 85 Foundation checks for the version 2 model, legacy migration, irregular fixtures, provenance and invalid imports.
- Run 597 sound Form I morphology checks, including 136 independent expected forms across six explicit vowel pairs.
- Run 57 Swift and 60 JavaScript root-input/search checks against a shared set of normalization fixtures.
- Run 27 Swift feedback context/auth/retry checks and 12 JavaScript feedback/queue tests using simulated HTTP responses.
- Run 20 Python adapter checks covering pinned revisions, homographs, canonical hamza, deferred templates, source labels, stable sense IDs, unsafe markup, formula-safe CSV and preservation of existing output after validation failure.
- Regenerate the browser projection and compare it with the checked-in file.
- Rebuild and compare deterministic pilot artifacts, verify source-excerpt and license hashes, validate the pilot with the Swift importer and compare its separate browser projection.
- Check root identifiers, selectable consonants, unique form numbers and required fields.
- Verify explicit hollow-root forms قَالَ, يَقُولُ and قُلْ.
- Verify absent roots and forms stay absent and malformed JSON fails decoding.
- Parse the Swift sources, check JavaScript syntax, lint the Xcode project and check patch whitespace.

## Native simulator verification

`bash scripts/build-ios.sh` succeeds using the installed Xcode 27.1 through its explicit developer directory. It builds arm64 and x86_64 simulator binaries with signing disabled. The shared version 2 JSON is included in the app bundle.

On an iPhone 17e simulator running iOS 27.0, the following checks passed through the native UI:

- Launch and load all three seed roots from the version 2 resource.
- Open كتب and navigate to the correspondence sense in Form III.
- Save كتب and find it in Saved roots.
- Return through the native back navigation to the picker.
- Select قول, open Form I, and verify قَالَ, يَقُولُ and قُلْ in the detail.
- Inspect the original example and entry reference controls in the accessibility tree.
- Look up a vocalized root through the typed input and open the intended family.
- Expand the new conjugation panel and select Imperative; distinguish the stored 2ms form from generated feminine/dual/plural forms.
- Inspect root-position labels, selected Arabic values and adjustable controls in the accessibility tree.
- Flag a stored present form, select an issue category and enter a test note through the on-screen keyboard.
- Submit with the connection unconfigured; verify the truthful saved-on-device state, keep the test report local, and find it in Your reports after a full app relaunch.

[Native hollow-root screenshot](screenshots/native-hollow-root.jpg) records the running app in Device Hub. The simulator was selected separately from devices running other projects. The system's active developer directory was not changed.

## Browser interaction checks

| Check | Result |
| --- | --- |
| Default root is كتب and the first root position is on the right | Passed |
| Wheel arrow buttons update the selected root | Passed |
| Arrow keys update the focused letter wheel and its accessible selection | Passed |
| Starter root buttons select the intended letters | Passed |
| Conjugate opens the selected root family | Passed |
| Verb detail displays Arabic, transliteration, translation and an original example | Passed |
| قول displays its explicit hollow-root past, present and imperative | Passed |
| Helpful and Needs work are mutually exclusive and can be toggled | Passed |
| Voting is labeled local and submits nothing online | Passed |
| Bookmark appears in Saved roots and survives a page reload | Passed |
| لتب displays a missing-entry state rather than invented meanings | Passed |
| كتب lists seven other forms as Not yet reviewed | Passed |
| Field notes link opens علم and its learning form | Passed |
| No horizontal page overflow at 390 or 320 pixels | Passed |
| Open detail panel fits a 390 pixel viewport | Passed |
| Browser console warnings or errors during the final flow | None observed |
| Version 2 migration retains Form III and VIII sense selection | Passed |
| Subscription sense reference points to pinned Wiktionary revision 93321679 | Passed |

## Dictionary pilot checks

The separate imported dataset contains 6 roots, 8 lexemes, 23 draft senses and 24 inflection records. Sixteen inflection cells are explicitly unrecorded. All content remains pending review, with Arabic variety unspecified. Three headwords requiring source-template resolution and one nested sense group remain deferred.

The pinned network fetch was rerun successfully on 19 October 2026 and reproduced all eleven excerpt hashes. The local license text and deterministic offline build passed. Attribution covers cached excerpts even when their entries are deferred. The original seed projection still compares exactly with its canonical source; no native source or bundled dictionary was changed for this pilot.

Browser checks passed for the pilot at 1280 by 900 and 390 by 844 pixels:

- Switch between seed and pilot datasets through the visible selector.
- Browse all six imported roots, including canonical ءكل and its أَكَلَ lemma.
- Open the separate subscription sense under Form VIII and verify its pinned entry reference.
- Display unimported present/imperative surfaces and examples as missing.
- Open the packaged credits page, inspect all eleven contributor-history links, and return to the explorer.
- Check that the home and detail layouts do not overflow the phone viewport horizontally.

The pilot import did not change the native bundled seed. The later morphology, search and feedback features were rebuilt and exercised in the native app; the shared projections now include their UI metadata.

## Sound Form I and feedback beta

The final native build passes with Xcode 27.1 for arm64 and x86_64 simulators. The browser was checked with the new conjugation/report controls at 390 by 844 and 320 by 740 pixels. No horizontal page or dialog overflow was measured. Typed lookup, jussive selection, exact-cell report context, issue categories, queued-save status, keeping an unsent report local, and persistence across a page reload passed. A stale cached HTML shell initially missed the new dialog; startup now supplies the feedback container/navigation when needed. Final syntax checks and the refreshed walkthrough pass.

The separate Docker-backed database suite passes:

```sh
bash scripts/check-feedback-db.sh
```

It runs a pinned official PostgreSQL 17 image in its own disposable container with no network or host ports. Mock Auth identities verify own-row visibility, denial of unauthenticated access, protected identity/status fields, rejection of updates/deletes and malformed/null context, duplicate retry receipts, changed-payload rejection and quota boundaries. Two simultaneous submissions compete for one remaining quota slot; exactly one succeeds. Test containers were stopped after verification.

The isolated PostgreSQL/Auth-mock suite remains the deterministic policy regression test. Hosted Supabase verification was added on October 22, 2026 against the dedicated Awzaan project: Anonymous Sign-Ins succeeded, two identities could read only their own rows, unauthenticated reads and client mutations were denied, identical retries remained idempotent, changed-payload retries failed, and the twenty-first new report in 24 hours was rejected. All 21 labeled hosted smoke-test rows were removed afterward. Security Advisor's anonymous-policy warning is expected because the policy is deliberately restricted by `auth.uid() = reporter_id`; its leaked-password warning does not affect the current anonymous-only client.

The native SwiftUI path also passed on the iPhone 17e simulator. A report for the كتب present-indicative cell was saved locally when the unsigned compile-check build could not persist its Auth session in Keychain. The queued report survived termination, replacement with a normally signed simulator build and relaunch; opening **Your reports** retried it, displayed **Sent for review**, and produced the expected hosted row and exact cell context. The labeled row was deleted after verification, leaving the hosted report table empty. This verifies failure-safe persistence and retry; an explicit airplane-mode toggle remains optional device coverage rather than a connection blocker.

## Learner beta preparation

The Awzaan display name, first-run onboarding, support/privacy disclosure and `PrivacyInfo.xcprivacy` are included in both unsigned and locally signed simulator builds. The privacy manifest validates as a property list, declares app-scoped `UserDefaults` access under `CA92.1`, and describes report content, anonymous user ID and reported-entry context as app-functionality data with no tracking. The 1024px app icon was flattened to an opaque PNG and compiles without asset-catalog warnings.

The signed build launched on the iPhone 17e simulator and presented the learner-beta onboarding with all three explanations and an accessible **Start exploring** action. Completing it returned to Explore and persisted `hasCompletedOnboardingV1 = true` while preserving the existing saved root and feedback outbox. The support/privacy view compiles into the signed build and remains available from Field notes. On October 26, 2026, a fresh Awzaan 1.0 build 3 generic-device Release archive succeeded, included the Awzaan display name, updated أوزان icon, privacy manifest and `ITSAppUsesNonExemptEncryption = NO`, and passed Xcode's store-oriented bundle validation. A local App Store Connect export then re-signed it with a Cloud Managed Apple Distribution certificate and the explicit App Store provisioning profile, with `beta-reports-active = true`. The candidate uploaded successfully, completed Apple processing, and now appears in TestFlight as **Ready to Submit** with a 90-day expiry; tester configuration and a final physical-device/TestFlight review remain. CAPTCHA remains disabled for the invitation-only friends beta because the required native challenge-token flow has not been added.

## Screenshots

- [Desktop explorer](screenshots/desktop-explorer.jpg)
- [Mobile explorer](screenshots/mobile-explorer.jpg)
- [Root family](screenshots/root-family.jpg)
- [Verb detail](screenshots/verb-detail.jpg)
- [Per-sense source reference](screenshots/entry-reference.jpg)
- [Imported pilot explorer](screenshots/pilot-desktop.jpg)
- [Pilot mobile detail with missing forms](screenshots/pilot-mobile-detail.jpg)
- [Sound Form I with report flags](screenshots/conjugation-mobile.jpg)
- [Contextual report form](screenshots/feedback-report-mobile.jpg)

These browser captures show the companion preview. The SwiftUI layout uses the same visual direction and data, but is not a pixel-identical rendering.

## Remaining checks

The native build blocker is resolved by using the installed Xcode through its explicit path. A large iPhone, iPad, Dynamic Type and full spoken VoiceOver pass remain unchecked. Named root-position controls are now present in the accessibility tree, but spoken Arabic/order still needs device review. Arabic content review, passive/energetic and irregular generation, audio, TestFlight/device feedback coverage and real community voting remain future work.
