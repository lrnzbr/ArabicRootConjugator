# Learner beta release

## Latest release — 1.0 (5)

December 15, 2026: all source and tooling are consolidated on the sole `main` branch and pushed to GitHub. Full checks and both backend suites pass. Build 5 archived and exported successfully, and Xcode confirmed successful App Store Connect upload. Apple reported the package as processing. Tester-group availability remains unverified because the browser Apple session is signed out; no group or invitation was modified. See [release stopping point](RELEASE_STOPPING_POINT.md) for source revision, artifact fingerprint and the short organizer action list.

The remainder records the earlier beta history; build 4 is the last user-tested physical-device version.

## Historical status

The native project is prepared for a private TestFlight build under the **Awzaan** display name. It has a 1024px opaque app icon, first-run learner onboarding, an in-app support and privacy explanation, an Apple privacy manifest, and an export-compliance declaration for its use of Apple-provided HTTPS encryption. The App Store Connect record uses the name **Awzaan** with the subtitle **Arabic Root Dictionary**. A fresh Release archive for Awzaan 1.0 build 3 succeeded on October 26, 2026 and passed Xcode's store-oriented bundle validation. Xcode exported a local 4.4 MB IPA with a Cloud Managed Apple Distribution certificate, the App Store provisioning profile for `dev.lorenzobrown.ArabicRootTranslator`, `beta-reports-active = true`, and symbols enabled. The same candidate was uploaded successfully and completed Apple processing with TestFlight status **Ready to Submit**, expiring in 90 days. Changing the bundle identifier would create a different App Store app and must be an explicit release decision.

The privacy manifest declares app-scoped `UserDefaults` access under required reason `CA92.1`. It conservatively declares the anonymous user identifier, report content and reported-entry context as data linked to the anonymous installation identity, used only for app functionality, never for tracking. The in-app explanation tells testers what stays local, what is sent with a report, and that submitted reports require organizer-assisted deletion during this beta.

## CAPTCHA decision

CAPTCHA remains **disabled for the small, invitation-only friends beta**. Supabase CAPTCHA protection applies to the sign-up endpoint used by anonymous Auth and requires both a provider secret in Supabase and a challenge token from the client. Enabling only the server setting would prevent the native app from creating an anonymous feedback identity.

Keep the current database quota, Auth IP rate limit and RLS controls for this beta. Revisit CAPTCHA before any public or uninvited distribution. At that point, choose Cloudflare Turnstile or hCaptcha, establish a stable challenge-host domain and recovery UX for the native app, add the resulting token to anonymous sign-up, and verify both success and failure on a physical device before enabling the Supabase toggle. See Supabase's [CAPTCHA guide](https://supabase.com/docs/guides/auth/auth-captcha) and [production checklist](https://supabase.com/docs/guides/deployment/going-into-prod).

## TestFlight handoff

The [friends beta setup sheet](TESTFLIGHT_SETUP.md) now contains the proposed organizer-only internal group, copy-ready TestFlight fields and a twelve-case device worksheet. These are prepared artifacts, not a created group. On November 12, 2026 the available session had no authenticated App Store Connect access; current build status, group creation/review and invitations remain pending.

The bundle ID is confirmed as `dev.lorenzobrown.ArabicRootTranslator` and the monitored beta support address is `lorenzo@vydr.io`. The archive uses the team's Apple Development identity; Xcode's App Store Connect export successfully re-signed it with the team's cloud-managed distribution certificate and explicit App Store provisioning profile. Before enabling testers or submitting an external beta review:

1. Confirm that automatic signing selects team `L63W9QSW59` for the registered `dev.lorenzobrown.ArabicRootTranslator` bundle ID.
2. Confirm that `lorenzo@vydr.io` remains monitored for beta support, privacy and report-deletion requests.
3. In App Store Connect privacy details, disclose **User Content**, **User ID**, and **Product Interaction** as linked to the user, used for app functionality, and not used for tracking. Reconcile the answers with `PrivacyInfo.xcprivacy` before every upload.
4. Confirm App Store Connect reads `ITSAppUsesNonExemptEncryption = NO` from the uploaded build; Awzaan uses Apple-provided HTTPS rather than proprietary or additional encryption.
5. Increment `CURRENT_PROJECT_VERSION` for every new upload. Keep `MARKETING_VERSION` stable within the beta unless the tester-facing version changes.
6. Open or recreate the Release archive in Xcode Organizer, select the intended App Store Connect record and let Xcode obtain the distribution signing assets, then validate and upload. Do not distribute the unsigned simulator build produced by `scripts/build-ios.sh`.

`config/ExportOptions-TestFlight.plist` is intentionally configured with `destination = export`, so command-line export creates a locally signed IPA without uploading it. Keep `manageAppVersionAndBuildNumber = false` so the checked-in build number remains authoritative. Upload remains a separate, explicit release action.

`config/UploadOptions-TestFlight.plist` is the corresponding explicit upload configuration. Use it only after the local export has passed and the intended version and build number have been confirmed.

For the first tester group, use a small internal or invitation-only cohort. Ask each tester to exercise:

- a typed Arabic root and the root wheels;
- at least one saved root after relaunch and in airplane mode;
- text at a larger Dynamic Type size;
- VoiceOver reading order for the three root positions;
- one clearly labeled feedback report, including a failed/offline send and later retry;
- the support/privacy page and the ability to find **Your reports**.

Record the device, iOS version, app build, root or cell involved, expected behavior and result. Do not apply a reported language correction directly to canonical data; route it through Arabic editorial review.

## Local verification

Run:

```bash
bash scripts/check.sh
bash scripts/build-ios.sh
```

The first command validates the data, morphology, search, feedback, project file, export-compliance setting, privacy manifest, display name and icon constraints. The second is an unsigned compile baseline for both simulator architectures. The Release archive, local App Store Connect export and build 3 upload also pass; the organizer has since confirmed an existing TestFlight installation. The remaining physical-device/TestFlight behaviors still need to be exercised and recorded.

## Organizer device session, November 12

The organizer confirms the installation shown in App Store Connect is theirs. Reuse the existing tester enrollment. The screenshot confirms the uploaded 1.0 (3) row, Ready to Submit, one invitation and one installation; it does not establish the handset model, iOS version or which behaviors work. The next operation is the [first device session](TESTFLIGHT_SETUP.md#first-device-session), including the labeled offline report and one-row receipt check. Group creation and external beta review are not prerequisites for testing an already installed build.

## Picker spacing candidate 1.0 (4)

The organizer reported that the ب dot in the row above selected ت overlaps it, making ت look like ث in build 3. The screenshot is preserved as [selector-overlap-build-3.png](screenshots/selector-overlap-build-3.png). The exact text-size setting was not separately confirmed.

Candidate build 4 replaces the SwiftUI wheel's implicit row sizing with a native UIPickerView bridge. Each row uses the Arabic font's line height plus 20 points of vertical clearance, at least 64 points total. The viewport reserves three rows; letter size and row height scale together with Dynamic Type. Each centered label clips to its own row. Root bindings, shortcut-driven selection and the existing adjustable accessibility interface remain wired; those interactions still require a device regression pass because the underlying wheel implementation changed.

The simulator build, signed generic-device Release archive and release checks pass. The archive was checked for version 1.0 (4), the unchanged bundle ID, the intended Supabase project and the privacy manifest. Distribution export succeeded, producing `/private/tmp/awzaan-testflight-1.0-4/ArabicRootTranslator.ipa`. Upload then failed before transfer because Xcode could not load valid Apple-account credentials (missing Xcode-Username) and requires App Store Connect access for team L63W9QSW59. Those command-line failures are historical: on November 13 the organizer confirmed a successful interactive upload after exiting Organizer full screen. Apple processing and TestFlight availability are not yet verified. This local compile/archive validation does not establish that the visual issue is resolved on the organizer's phone.

Retest ب, ت and ث at normal text size and the largest accessibility size, scroll through dotted letters in all three columns, choose each root shortcut and adjust the columns with VoiceOver. Confirm selected letters match the resulting root, dots remain distinct and the Conjugate button stays reachable by scrolling.

The signed archive is `/private/tmp/awzaan-1.0-4.xcarchive`. The following command is retained as the historical retry procedure. Build 4 has since been uploaded by the organizer; do not run it again merely to verify processing:

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -exportArchive \
  -archivePath /private/tmp/awzaan-1.0-4.xcarchive \
  -exportPath /private/tmp/awzaan-testflight-upload-1.0-4 \
  -exportOptionsPlist config/UploadOptions-TestFlight.plist \
  -allowProvisioningUpdates
```

Run from the repository root. This command performs the upload, not just a local export. Verify successful upload and Apple processing before telling the organizer to install build 4.

### Upload retry after reauthentication

The organizer reported Xcode ready. A fresh upload attempt in Xcode 27.2 still exited 70 with Failed to Use Accounts / App Store Connect access for L63W9QSW59 required. The earlier missing Xcode-Username message no longer appeared. Both Xcode 27.2 and Xcode-27.1 were running; trying the same archive with 27.1 produced the same team-access error. No successful upload is claimed, and no certificates, accounts or permissions were removed or changed.

The prepared archive was opened with `/Applications/Xcode.app` so the organizer can use its interactive Organizer distribution flow: select 1.0 (4), Distribute App, then the TestFlight/App Store Connect upload method and the Apple account/team that owns Awzaan. Labels may differ by Xcode version. If it stops, capture the exact account/team or error screen before further changes. Do not create a replacement app, change the bundle ID or increment the build solely because of this account error.

### Build 4 uploaded, November 13

The organizer confirmed that exiting full screen made Distribute App respond and that the app uploaded to App Store Connect. Record build 1.0 (4) as uploaded by user report; do not retry its upload or create another build for the earlier UI problem. Apple processing, assignment to the existing tester group and installation of build 4 are still unverified. The phone's last confirmed installed version remains 1.0 (3).

Next confirm that 1.0 (4) is processed under Awzaan > TestFlight. If the update is not offered to the organizer, add build 4 to the existing tester group. Update through TestFlight without deleting the app. Confirm the installed build is 4, then compare ب / ت / ث at both normal and largest accessibility sizes in all three wheels, try the root shortcuts and verify that Conjugate opens the selected root. Follow with the adjustable VoiceOver test. Preserve the build 3 failure as historical evidence until the new-build result is recorded.

### Build 4 installed and selector retest passed

The organizer confirms installed TestFlight 1.0 (4), separated letters at normal and largest text sizes, and working root shortcuts and Conjugate. These user-reported device results close the dotted-letter overlap regression. No code change or new upload is needed for this result. The next test is VoiceOver, followed by the remaining larger-text screens and device matrix. This confirmation does not imply that all accessibility or typed-input cases pass.

### Build 4 VoiceOver check passed

The organizer confirms that wheel labels/values are announced correctly, letter adjustments work and focus returns after dismissing the report sheet. Continue with the [held-report test](TESTFLIGHT_SETUP.md#next-test-hold-and-resume-a-meaning-report), verifying the unsent state before allowing an explicit resume. Larger-text screens beyond the selectors and the remaining device matrix are still pending.
