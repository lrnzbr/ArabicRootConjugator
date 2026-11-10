# Learner beta release

## Current status

The native project is prepared for a private TestFlight build under the **Awzaan** display name. It has a 1024px opaque app icon, first-run learner onboarding, an in-app support and privacy explanation, an Apple privacy manifest, and an export-compliance declaration for its use of Apple-provided HTTPS encryption. The App Store Connect record uses the name **Awzaan** with the subtitle **Arabic Root Dictionary**. A fresh Release archive for Awzaan 1.0 build 3 succeeded on October 26, 2026 and passed Xcode's store-oriented bundle validation. Xcode exported a local 4.4 MB IPA with a Cloud Managed Apple Distribution certificate, the App Store provisioning profile for `dev.lorenzobrown.ArabicRootTranslator`, `beta-reports-active = true`, and symbols enabled. The same candidate was uploaded successfully and completed Apple processing with TestFlight status **Ready to Submit**, expiring in 90 days. Changing the bundle identifier would create a different App Store app and must be an explicit release decision.

The privacy manifest declares app-scoped `UserDefaults` access under required reason `CA92.1`. It conservatively declares the anonymous user identifier, report content and reported-entry context as data linked to the anonymous installation identity, used only for app functionality, never for tracking. The in-app explanation tells testers what stays local, what is sent with a report, and that submitted reports require organizer-assisted deletion during this beta.

## CAPTCHA decision

CAPTCHA remains **disabled for the small, invitation-only friends beta**. Supabase CAPTCHA protection applies to the sign-up endpoint used by anonymous Auth and requires both a provider secret in Supabase and a challenge token from the client. Enabling only the server setting would prevent the native app from creating an anonymous feedback identity.

Keep the current database quota, Auth IP rate limit and RLS controls for this beta. Revisit CAPTCHA before any public or uninvited distribution. At that point, choose Cloudflare Turnstile or hCaptcha, establish a stable challenge-host domain and recovery UX for the native app, add the resulting token to anonymous sign-up, and verify both success and failure on a physical device before enabling the Supabase toggle. See Supabase's [CAPTCHA guide](https://supabase.com/docs/guides/auth/auth-captcha) and [production checklist](https://supabase.com/docs/guides/deployment/going-into-prod).

## TestFlight handoff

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

The first command validates the data, morphology, search, feedback, project file, export-compliance setting, privacy manifest, display name and icon constraints. The second is an unsigned compile baseline for both simulator architectures. The Release archive, local App Store Connect export and build 3 upload also pass; tester configuration and the physical-device/TestFlight run remain release operations rather than local checks.
