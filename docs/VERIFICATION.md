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

## November 12 TestFlight preparation checks

The organizer selected a single tester address in chat. The prepared active group is **Awzaan Internal QA**, contingent on that address being an eligible existing App Store Connect user. Its personal address is not copied into repository artifacts. The external friends group is deferred. [Setup details](TESTFLIGHT_SETUP.md), copy-ready TestFlight fields and a twelve-case physical-device worksheet are prepared; all device cases remain `not_run`. No Apple group, review submission or invitation was created by this session, which has neither authenticated browser-control tools nor configured App Store Connect API credentials. The historical 1.0 (3) upload still needs a current hosted-status check.

A fresh `bash scripts/check.sh` initially found that the bundled CC BY-SA 4.0 text lacked one final newline. The official file from `https://creativecommons.org/licenses/by-sa/4.0/legalcode.txt` matches the manifest's existing SHA-256 `28a9529c7d0bb4dc51f4bf5c116a3d16ef247a052f7591466768ddf563fd1cf5`. Restoring that exact file resolves the failure; the checksum was not changed. `.gitattributes` preserves its byte representation and permits the official final blank line.

The full check script then passed: 85 model, 597 morphology, 57 Swift search, 60 JavaScript search, 27 Swift feedback, 12 JavaScript feedback and 20 pilot-import checks, plus deterministic projections, project/privacy/export settings and icon validation. Prepared group settings, local setup links, worksheet structure and `git diff --check` also pass. These local checks do not verify TestFlight enrollment or a physical-device installation.

## Organizer TestFlight installation confirmed

On November 12 the organizer confirmed that the existing installation is theirs. Their App Store Connect screenshot shows Awzaan 1.0 (3), Ready to Submit, a group badge AI, one invitation and one installation. TF-01 is now partial_user_confirmed: installation is reported, but onboarding/relaunch, handset/iOS and the installed build remain unverified. No duplicate group or invitation is needed for this round. The exact comment `TESTFLIGHT-DEVICE-01: offline retry test` currently matches zero hosted reports; subsequent receipt/context/duplicate verification will follow the organizer's offline/retry exercise. No device test has been marked passed from that backend readiness query.

## First organizer device results

The organizer confirms TestFlight 1.0 (3) and successful offline saved-root use on their reported iPhone Duo / iOS 27.3 developer beta. TF-05 is pass_user_reported. Onboarding-specific behavior remains unconfirmed.

TF-06 is partial_delivery_unverified. The organizer reports Sent for review, but the exact comment `TESTFLIGHT-DEVICE-01: offline retry test` matches no hosted row and a latest-reports query returns none. A separate ownership check confirms current_user postgres, table owner postgres, rolbypassrls true and total feedback row count zero in project jxdwebvhkcvlicskwykx via Supabase Vydrio. A last-24-hours log search also returned no matching submit_feedback events; log coverage is not sufficient to prove the phone made no request. The local archive search found no available Awzaan archive to inspect; the repository configuration points to the intended project but does not prove which resource was packaged in the installed binary.

The exact on-device report comment has been requested. No report row was deleted or modified, no delivery assertion was inferred from the UI alone, and no code change has been made for this unresolved discrepancy. Larger-text testing can proceed independently; hosted context and duplicate checks remain pending until the report is identified.

## Device report receipt verified

The organizer clarified that the actual comment was `Testflight message`. A later Supabase Vydrio query returned one total feedback row and exactly one case-insensitive, trimmed comment match: report `be5498a5-e28b-4d37-a460-5996f0986ade`, created at `2026-11-13T03:49:24.111911Z` (November 12 in the organizer's America/Mexico_City timezone), with pending review status. Context matches the stored كتب Form I perfect, كَتَبَ, Past · he, cell `perfect:notApplicable:active:third:singular:masculine`, dataset seed-2.0.0 and sense revision 1. The row remains available for inspection; it was not edited or deleted.

TF-06 is now pass_user_reported_server_verified: the handset flow is reported by the organizer and server persistence is independently verified. There is no duplicate at this snapshot; that is not evidence that every device retry scenario was exercised. TF-07 is partial_server_verified because this report covers a stored cell, not a generated cell or a meaning target. The previous empty-table observation is retained above as history and superseded by this subsequent successful receipt. No client or database code change was required. Larger-text testing is next.

## Picker overlap regression and build 4 candidate

Build 3 fails the selector-layout portion of TF-09 by user report and screenshot: the dot below ب above selected ت visually merges with ت. The source used a fixed 38-point Text inside a SwiftUI wheel with implicit row heights. The fix supplies explicit native UIPickerView delegate row heights from an Arabic UIFont plus padding, scales the font and geometry together, clips each row label and keeps three visible rows. The existing binding and accessibility adjustments are preserved in source. Build number 4 is reserved; the release check now validates consistent positive Debug/Release build numbers rather than permanently requiring 3.

Both simulator architectures compile; the signed Release archive succeeds; scripts/check.sh passes. The archived bundle's version, bundle ID, public feedback project and privacy manifest were checked. No new build has been verified visually on a simulator or phone in this session; TF-09 stays failed/pending retest until a new-build device result is recorded. Distribution export also succeeded and produced a signed IPA. The subsequent upload command exited 70: Xcode reports invalid cached credentials, missing Xcode-Username and required App Store Connect access for team L63W9QSW59. No upload success or Apple-processing status is claimed; reauthentication is the next user action.

## Build 4 upload retry after Xcode reauthentication

The user reported Xcode ready. The command-line retry with Xcode 27.2 failed immediately with exit 70 and App Store Connect access for team L63W9QSW59 required; the prior missing-username diagnostic was absent. A read-only process-path check found both Xcode.app (27.2) and Xcode-27.1.app running, so the same archive was tried once with 27.1; it returned the same account/team-access error. No upload success or processing status is recorded. The existing signed archive was opened in Xcode for the organizer's interactive distribution flow. Local signing/export success remains distinct from authenticated upload access.

## Build 4 interactive upload confirmed, November 13

The organizer reports that exiting full screen restored the Distribute App button and the app uploaded to App Store Connect. Build 1.0 (4) is recorded as uploaded_user_reported_processing_unverified. The earlier command-line account failures remain historical; no further upload attempt was made after the user confirmed success. Apple processing, existing-group assignment and installed build 4 have not yet been verified. Build 3 remains the last confirmed handset version. The next test is the build 4 picker regression at normal and largest text sizes, followed by root-shortcut and VoiceOver checks.

## Build 4 device selector regression passed

The organizer confirms installed 1.0 (4), clear letter separation at normal and largest text sizes, and functional root shortcuts/Conjugate. Added TF-09-R1 and TF-02-R1 as pass_user_reported, retaining the earlier build 3 selector failure and its screenshot. TF-09 is partial because larger-text details/conjugations/report-sheet coverage is not separately confirmed. TF-02 typed vocalized lookup and TF-10 VoiceOver remain uncompleted. No additional build/test execution was needed for these documentation-only result updates.

## Build 4 VoiceOver result and hold-test preparation

The organizer confirms correct wheel announcements, working letter adjustment and restored focus after closing the report sheet. TF-10 is pass_user_reported for build 1.0 (4); no code changes or new upload were required. The next test is TF-08 hold/resume using the exact comment TESTFLIGHT-HOLD-01 on a meaning target. A read-only baseline query returned zero matching rows. Device hold persistence, absence after reconnect and the later explicit-send receipt remain untested; TF-08 remains not_run until those observations arrive.

## Held report remains local

The organizer confirms TESTFLIGHT-HOLD-01 still displays Kept on this device after reconnect/restart and that Send this report has not been selected. A subsequent Supabase Vydrio query returned zero matching rows using a case-insensitive trimmed exact-comment match. TF-08 is partial_hold_verified_resume_pending: the reported hold scenario passes, but explicit resume, hosted receipt/context and duplication checks are pending. No report was inserted, altered or removed by the agent.

## Meaning reports received; held-report identity unresolved

The organizer reports explicit resume followed by Sent for review, then clarifies the comment was test. The previous held-state absence checks searched TESTFLIGHT-HOLD-01 and did not verify absence of the actual item; that earlier conclusion is corrected here. A new Supabase query finds two case-insensitive trimmed test matches, IDs b3fa5374-e27c-4766-9510-1a5677a50d2e and 42076be9-692d-4c75-a1f2-610e0c70a1e2. They have distinct device creation timestamps (20:55:56Z and 20:56:14Z) and server receipt timestamps (20:55:58.228215Z and 20:58:22.24301Z), all November 13. Both are pending meaning reports for the Form I meaning to write, target sense, sense revision 1 and seed-2.0.0.

Meaning context is verified. Exactly-one submission/hold-resume identity remains unresolved until the organizer confirms whether two drafts were intentionally created. Different IDs and creation times are consistent with separate report creation but do not alone establish the user action that caused it. No rows were edited/deleted and no speculative code fix was made. TF-08 is partial_resume_received_identity_pending; TF-07 still lacks generated-cell coverage. Next independent test: vocalized lookup, invalid length and unknown sample root.

## Two intended meaning reports confirmed

The organizer confirms creating the two test reports separately and that this is expected behavior. Two intended drafts match the two distinct hosted IDs already inspected; no unintended duplicate is observed. TF-08 is pass_user_reported_server_receipts_verified for held persistence/resume and the received meaning reports. The historical held-phase absence check was for a different comment and is not retroactively counted as independent evidence. No code fix or remote mutation was needed. Vocalized, short and missing-entry lookup checks remain next.


## Local content agent and metadata — 2026-12-12

- Registered the user-supplied 941-page PDF by SHA-256, indexed all pages locally, and completed actual Codex extraction of PDF pages 111 and 236. Six pending candidates, twelve senses; no quarantined entries in that batch. The installed prompt now also warns about collective/colloquial and poetry-terminology abbreviations.
- Published the validated local draft dataset `agent-e37a2e5740358dbd`: nine roots, thirteen lexemes, nineteen senses, twenty-seven stored inflection cells. Native and browser projection agree. Thirteen starter taxonomy terms, zero inferred usage claims; nested/custom metadata and frequency are tested with explicit synthetic fixtures.
- Full `bash scripts/check.sh` passes: original 85 model checks, 597 morphology checks (136 independently specified expected forms), 57 Swift search checks, 60 JavaScript search checks, 15 new Swift metadata checks, 15 content-worker tests, existing Swift/JavaScript feedback and pilot checks, resource projection comparison, native syntax and project/privacy lints.
- `python3 scripts/check-content-db.py` passes 23 isolated PostgreSQL 17 checks: immutable/idempotent snapshots, source identity, foreign keys/claim scope, JSONB filters, full-text search, frequency requirements, transactional rollback and denial for anon/authenticated/service_role.
- `bash scripts/build-ios.sh` succeeds for arm64 and x86_64 simulator targets with the new root catalog and metadata views.
- Applied `private_lexical_content_catalog` through Supabase Vydrio to Juthoor `jxdwebvhkcvlicskwykx`. Imported the matching snapshot: 75 lexical records, 13 terms, zero assertions. Owner query confirmed all three existing feedback reports remain; all client roles lack schema usage. Catalog RLS-without-policy informational advisories are intentional. Existing anonymous-feedback and leaked-password advisories remain outside this change. Optional vectors SQL has not been applied; no semantic-search feature or model has been enabled.
- No new TestFlight archive/upload or physical-device verification was performed for this content milestone. The first source-derived batch remains pending Arabic review.


## Main consolidation and TestFlight 1.0 (5) — December 15, 2026

- Fetched remote branches; there was only master, with no open PRs, other worktrees or stashes. Committed the outstanding app, content-agent, backend, test and documentation work. Renamed to main, pushed, changed the GitHub default to main, then removed master after verifying its tip was an ancestor. Full history is retained.
- Incremented both configurations to build 5. Full check.sh, 23 PostgreSQL content catalog checks, feedback RLS/ownership/idempotency checks and concurrent daily-quota test pass. Tester CSV line endings were normalized before release.
- Signed generic-device Release archive and local distribution export succeeded. Packaged version/build, bundle ID, 9-root/19-sense dictionary, privacy manifest, and configured Supabase URL were checked. The IPA resource equals the committed canonical resource byte-for-byte.
- Uploaded from app-source commit df30d9a7394e5081a13e31e645ead039d9374b04. Xcode reported Uploaded package is processing, Upload succeeded, Uploaded ArabicRootTranslator, EXPORT SUCCEEDED. Final Apple processing and assignment to the existing tester group are unverified because the browser session is signed out. No new invitations/groups were created.
- Live backend is ACTIVE_HEALTHY with anonymous sign-ins enabled. Existing three reports and owner-scoped RLS policies are intact; catalog snapshot matches the app. There are no required backend changes for this private beta.
- Release commands, source-commit record and artifact locations are documented in RELEASE_STOPPING_POINT.md. Signed output/logs are ignored under .release-artifacts/1.0-5/; all reproducible source and scripts are committed in the repository.
