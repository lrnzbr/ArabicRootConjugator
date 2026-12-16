# Community-review beta — 1.0 (6)

## Candidate and scope

Release preparation is in progress. Build 6 has not yet been verified as uploaded or available to testers. Build 5 is the previously verified upload; build 4 is the last physical-device installation reported by the organizer.

Build 6 adds native sourced translation suggestions, save-before-send persistence, a retry inbox, paginated online expert-approved meanings and the external expert portal link. It preserves the existing bundled nine-root/nineteen-meaning offline dictionary, conjugation, bookmarks and contextual issue reports. Imported PDF meanings remain pending in the hosted moderation queue; they do not become public or offline content automatically.

The public portal supports email-confirmed expert applications, trusted review, administrator onboarding/suspension/reversals and audit history. Its production email delivery and first administrator still require verification. See [expert review](EXPERT_REVIEW.md) for backend checks and configuration requirements.

## Verification before signing

- `bash scripts/check.sh` passed for the committed release candidate, including native archive recovery, model/morphology validation, portal persistence/confirmation returns and content-worker tests.
- Earlier signed native runtime tests verified a real pending suggestion and a crash/relaunch/retry with exactly one matching hosted record. This is simulator evidence, not a physical-device build-6 result.
- The review backend previously passed 56 isolated PostgreSQL checks and a 121-action browser regression, including concurrent review/quota enforcement and lost-receipt recovery. No production expert approvals were fabricated for testing.
- Hosted confirmation-return cleanup was checked with synthetic fragment values: the address bar was cleaned, sign-in remained required, and public browsing still worked. Actual confirmation-email delivery remains unverified.

## Release procedure and evidence

From clean committed main, run `bash scripts/testflight.sh archive`, then `export`, then `upload`. Artifacts, logs and the archived source commit are retained under ignored `.release-artifacts/1.0-6/`. Confirm the archive's version/build, bundle ID, source commit and bundled dictionary before uploading. Record the actual upload outcome afterward; a signed archive alone does not establish TestFlight availability.

Prepared tester instructions and Apple review notes are under `config/testflight/`. They are local artifacts, not proof that App Store Connect metadata was updated.

## Organizer actions

- After a verified upload, wait for Apple processing and install 1.0 (6). If it is not offered to the existing enrollment, add build 6 to the existing TestFlight group; no new invitation is needed.
- Verify the Supabase Auth Site URL/redirect and SMTP settings as described in EXPERT_REVIEW.md. Register and confirm the organizer's portal account, then supply its email for verified first-administrator activation.
- Keep the project active, email confirmation enabled and the existing anonymous sign-in path usable. CAPTCHA requires a native challenge flow before it can be enabled for native anonymous submissions.
- Test a sourced suggestion, then an offline/relaunch/reconnect/retry. Retain the unique test marker so exactly-one-row delivery and correct Arabic/meaning context can be checked in Supabase.
- Keep the Mac online with the original PDF and private `.content-agent/` state available while the full-page extraction worker runs. Use the coverage report to inspect skipped/quarantined material after completion.
