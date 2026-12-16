# Awzaan testing handoff — December 15, 2026

## Repository

All application and tooling source is in this repository. `main` is the consolidated branch; the former `master` history is retained. Private extraction state (`.content-agent/`), generated draft exports and signed release artifacts (`.release-artifacts/`) are intentionally ignored. The source PDF remains a user-provided local reference, not an application-code dependency for building or testing the bundled dictionary.

## Release candidate

Version **1.0 (5)** includes nine roots, thirteen verb entries and nineteen meanings; all new source-derived content is labeled for Arabic review. The root catalog supports searching roots, English meanings and future usage labels. The build preserves the existing selector-spacing, VoiceOver and contextual-report features.

From clean committed `main`:

```sh
bash scripts/check.sh
python3 scripts/check-content-db.py
bash scripts/check-feedback-db.sh
bash scripts/testflight.sh archive
bash scripts/testflight.sh export
bash scripts/testflight.sh upload
```

The explicit upload command sends to App Store Connect using the existing Xcode account and team L63W9QSW59. Archive/export/source-commit records stay under `.release-artifacts/1.0-5/`. Upload and Apple processing outcomes are recorded below after verification. A successful signed archive alone does not establish TestFlight availability.

## Backend actions for the organizer

No new backend setup is needed for this private testing round. Juthoor (`jxdwebvhkcvlicskwykx`) is the configured Supabase project. Anonymous sign-ins and owner-scoped reporting are already deployed. Keep the project active and retain the current public client configuration. The lexical catalog is private by design and the app reads its bundled dictionary offline.

- Keep CAPTCHA disabled for this invitation-only beta until the native challenge flow is implemented; enabling it alone blocks anonymous report sign-in.
- Keep `lorenzo@vydr.io` monitored for support and deletion requests. Submitted-report deletion is organizer-assisted in this beta.
- To continue extraction later, retain the original PDF and local `.content-agent/` directory; the installed app does not need either.

The existing anonymous-access notice reflects intended owner-scoped reports. Private-catalog RLS-without-policy notices reflect denied app access. Password-leak protection, Auth connection allocation and unused-index notices do not block the current anonymous testing flow. No schema or Auth setting was changed merely to clear advisory notices.

## Suggested device tests

- Install 1.0 (5) when it is available to the existing TestFlight group; check the displayed build number.
- Browse all roots and open درس. Compare several draft meanings, source/page notes and visibly missing examples/forms.
- Save a new root, relaunch in airplane mode and confirm offline lookup.
- Submit one clearly labeled report from a new meaning; retry the same queued report after reconnecting. Keep the report ID/comment for hosted verification.
- Check portrait/landscape, larger text and VoiceOver on the catalog and meaning screens.

## Release outcome

- Full application/data checks and both isolated backend suites passed.
- Signed Release archive and App Store Connect distribution export passed for 1.0 (5), bundle `dev.lorenzobrown.ArabicRootTranslator`, team `L63W9QSW59`.
- Uploaded successfully on December 15, 2026. Xcode reported **Uploaded package is processing**, **Upload succeeded**, and **EXPORT SUCCEEDED**. Apple processing completion and group availability have not been independently verified.
- App-source commit: `df30d9a7394e5081a13e31e645ead039d9374b04`. Subsequent handoff edits affect release documentation only.
- Exported IPA SHA-256: `3dd014e90752196009fa858df46ed94b9b2defe9599db1b4d4e8804255981260` (4,728,518 bytes). Its bundled dictionary matches the committed resource exactly.
- Repository check: only local/remote `main`, GitHub default `main`, one worktree, no stashes, full earlier history retained. All source/tooling is committed; private state and signed artifacts remain ignored.
- Live backend check: Juthoor ACTIVE_HEALTHY, anonymous sign-ins enabled, feedback RLS/ownership policies present, three existing reports retained, and the nine-root/nineteen-sense catalog snapshot matches the bundled dictionary. App roles have no private-catalog access.
- The browser App Store Connect session is signed out. No new Apple invitations, groups, review submissions or tester-access changes were made. The successful upload used the existing Xcode account.

### Remaining actions for the organizer

- Wait for Apple to finish processing build **1.0 (5)**, then install it from TestFlight.
- If it is not offered to your existing tester enrollment, sign in to App Store Connect → Awzaan → TestFlight and add build 5 to your existing group. Resolve any processing/compliance prompt Apple displays for this build; no such prompt was observed in the upload.
- No Supabase migrations, keys, account reconnection or other backend setup are required for this private testing round.
