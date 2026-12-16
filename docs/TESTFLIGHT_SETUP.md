# TestFlight organizer beta setup

Updated November 12, 2026. **The organizer confirms they already have Awzaan installed through TestFlight. Reuse that existing enrollment; no new group or invitation is required for this single-tester round.** The supplied App Store Connect screenshot shows version 1.0 build 3, Ready to Submit, a group badge labeled AI, one invitation and one installation. The exact group name/type remains unverified; the organizer subsequently confirmed installed build 1.0 (4). No Apple groups, review submissions or invitations were created by this session.

The user chose **only the organizer** for this first round. Their existing installation is enough to start device testing; do not block the session on group administration. The address was supplied in chat and is deliberately not copied into repository artifacts. External friends testing is deferred.

## Group settings

| Setting | Prepared value |
| --- | --- |
| App | Awzaan |
| Bundle ID | `dev.lorenzobrown.ArabicRootTranslator` |
| Apple team | `L63W9QSW59` |
| Candidate | 1.0 (3), visible in the supplied App Store Connect screenshot |
| Active group | Reuse existing enrollment; badge AI, exact group name/type unverified |
| Future friends group | Awzaan Friends Beta, external; deferred |
| Existing group handling | Do not create a duplicate group for the organizer |
| Public invitation link | Disabled |
| Automatic distribution | Disabled for this initial setup |
| Feedback email | lorenzo@vydr.io |
| Testers | Organizer confirms they are the existing installation |

Internal testers must already be eligible App Store Connect users with app access. If the requested organizer address is not in that list, ask whether to use a different existing Apple-team address or switch to external testing; do not add or broaden an Apple-team role automatically. Future friends do not need App Store Connect roles. Apple requires an internal group before an external one can be created and requires the external build to pass the applicable TestFlight review. Reuse matching groups rather than creating duplicates. Do not enable automatic distribution to existing testers as a side effect of creating the group.

## First device session

The organizer reports **iPhone Duo, iOS 27.3 developer beta**. These labels are recorded as supplied, without independent hardware/OS verification. The organizer confirms the installed version is **1.0 (3)**. The app must remain installed throughout these checks so local state can be tested.

1. Search for كتب using the typed field, then find the same root with the letter wheels. Open Form I. Both routes should reach the same entry.
2. Save كتب, enable airplane mode and turn Wi-Fi off, force-close Awzaan, then reopen it. The root should still be saved and its bundled entry should open.
3. While offline, flag a conjugated form and enter exactly `TESTFLIGHT-DEVICE-01: offline retry test`. Send once. It should be saved locally, without claiming successful delivery.
4. Close and reopen Awzaan while offline. Find the same item in Your reports. Reconnect, then select Retry queued reports if it has not sent automatically. It should become Sent for review.
5. Tell Codex the observed results and whether the report says Sent for review. Codex can then verify one matching hosted row, its root/cell context and lack of duplicates. Do not submit the same comment as another new report to test retry; retry the original queued item.

The organizer has now confirmed that the saved root worked offline and that a report shows Sent for review. **Hosted delivery is now verified:** after the organizer identified the actual comment as `Testflight message`, a subsequent query found exactly one hosted report, ID `be5498a5-e28b-4d37-a460-5996f0986ade`, pending review, for كتب / كَتَبَ / Past · he. Stored cell identity, dataset version and sense revision are present. The earlier query genuinely saw an empty table; it is historical and is superseded by this later receipt. No duplicate is visible at this check. Meaning and generated-cell report contexts remain separate device checks.

The hosted baseline for that exact report comment was zero rows on November 12, 2026. This is a read-only readiness check, not a successful device submission. Dynamic Type, VoiceOver, missing-data cases, hold/resume, support/privacy and additional screen sizes follow this first session.

## Ready-to-copy fields

- [Group plan](../config/testflight/friends-beta-plan.json): desired settings, not an App Store Connect API payload or proof of remote state.
- [Beta description](../config/testflight/beta-description.en-US.txt).
- [What to Test](../config/testflight/what-to-test.en-US.txt).
- [Review notes](../config/testflight/review-notes.en-US.txt).
- [Device-session worksheet](../tests/testflight-device-matrix.csv): twelve base cases plus focused build 4 regression results; each result retains its own build and evidence. Record each physical-device session separately; a simulator check does not substitute for TestFlight installation.

Verify the Beta App Review contact name and phone number, any required URLs, and current privacy/export-compliance answers in App Store Connect. The support email is known, but the review contact phone number is not recorded here. Do not invent missing contact details or assert that Arabic editorial review has finished.

## Future group administration (not a blocker for the installed organizer)

1. Open Apps > Awzaan > TestFlight under the intended Apple team. Confirm the bundle ID, version/build, processing status, expiry, export compliance and whether any beta review is already pending or approved. Do not upload another build or resubmit an existing review unnecessarily.
2. Reuse or create Internal Testing > Awzaan Internal QA. Leave automatic distribution off, so later uploads are not silently sent to this group.
3. In the eligible internal-user list, verify the exact organizer address supplied in chat. Add only that user. If it is unavailable, obtain the organizer's decision before switching addresses, adding team access or using an external group.
4. Add the eligible 1.0 (3) build to the group and attach the prepared What to Test text where supported. Internal testing does not use the external beta-review submission path.
5. Verify the group shows the intended user and build, record its actual IDs and distribution state, and confirm the organizer can accept the TestFlight invitation and install. The physical-device step needs the organizer's participation.
6. Use the device-session worksheet and inspect a clearly labeled report in Supabase. Route language corrections through editorial review before changing canonical data.
7. When friends are added later, create/reuse the deferred external group, reconcile Test Information/review-contact fields and submit for the applicable TestFlight review. Keep public-link distribution off. Only notify addresses explicitly supplied for that phase.

## Access for future Apple-account changes

The session currently has no App Store Connect connector, authenticated browser automation tool, local ASC CLI, or configured App Store Connect API credentials. Repository access and Supabase access do not provide Apple account access.

An App Store Connect API key available as a local .p8 file, its Key ID and Issuer ID can enable supported API operations. The owning account must have the appropriate Apple role. Keep the key outside the repository and never paste its contents into chat. Alternatively, the organizer can apply the prepared settings in the dashboard and provide the resulting group/build state. Do not extract or repurpose Xcode session credentials.

## Apple references

- [Invite external testers](https://developer.apple.com/help/app-store-connect/test-a-beta-version/invite-external-testers).
- [Provide test information](https://developer.apple.com/help/app-store-connect/test-a-beta-version/provide-test-information).
- [Add internal testers](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers).

## Next independent test: larger text

Use iPhone Settings > Accessibility > Display & Text Size > Larger Text. Enable Larger Accessibility Sizes and move the slider to the largest size. Open Awzaan and inspect the root picker, a كتب Form I detail/conjugation view, Your reports and a new report sheet. Do not send another report during this layout check. Confirm text does not overlap, Arabic vowel marks stay readable, and primary navigation plus Close/Send controls remain reachable. Record any affected screen and a screenshot. Restore the previous text size afterward.

Apple reference: [Make text easier to read](https://support.apple.com/guide/iphone/iph3c076905a/ios).

## Build 4 picker-spacing retest

The organizer's build 3 screenshot shows a ب dot overlapping selected ت. The source fix gives the native picker font-based row heights and isolated labels that scale with text size. The signed archive and distribution export for 1.0 (4) pass. On November 13 the organizer confirmed successful interactive upload after exiting full screen in Organizer. Command-line account errors are historical; do not upload this build again. Confirm Apple processing and availability in the existing tester group before the retest. Keep the installed build 3 and its reports intact. After build 4 is uploaded/processed and available to the existing tester group, install it and retest ب / ت / ث at normal and largest text sizes, root-shortcut selection and VoiceOver adjustments. TF-09 stays failed/pending retest until that device result is recorded.

## Build 4 selector and VoiceOver checks passed

The organizer confirms installed 1.0 (4), clearly separated letters at normal and largest text sizes, and working root shortcuts/Conjugate. The selector defect is resolved by device report; broader detail/conjugation/report-sheet larger-text behavior is not implied. The worksheet retains the build 3 failure history and adds TF-09-R1 and TF-02-R1 for the narrower build 4 passes.

For the next session, turn VoiceOver on using Siri or Settings > Accessibility > VoiceOver. With VoiceOver, one-finger left/right swipes move focus; double-tap activates the focused item; up/down swipes adjust an adjustable selector. Use Siri to turn VoiceOver off afterward if needed.

1. Focus the rightmost wheel. Check that its position (Root letter 1, on the right), current Arabic letter and adjustment hint are understandable. Swipe up/down and confirm the selected value changes one letter at a time.
2. Repeat for the middle and left wheels. Note the traversal order, any duplicate/unnamed controls and whether focus stays on the adjusted wheel.
3. Activate the كتب root shortcut, then Conjugate. Confirm the resulting root is كتب and navigation remains understandable.
4. Open Form I, focus Report this meaning or a cell flag and open the report sheet. Find Close, dismiss it and check that focus returns to a sensible place. No report submission is needed.
5. Report any missing label, unintelligible Arabic value, stuck focus or control that cannot be reached. The organizer subsequently confirmed correct wheel announcements, working adjustments and restored report-sheet focus; TF-10 is now pass_user_reported.

Apple guidance: [VoiceOver gestures](https://support.apple.com/guide/iphone/iph3e2e2281/ios) and [turn VoiceOver on/off](https://support.apple.com/guide/iphone/iph3e2e415f/ios).

## Next test: hold and resume a meaning report

Use the installed build 1.0 (4). In كتب Form I, select Report this meaning. Turn on airplane mode and turn Wi-Fi off. Enter exactly `TESTFLIGHT-HOLD-01`, send once and wait for the saved-on-device state. Choose Keep on this device. Reconnect, force-close/reopen Awzaan and open Your reports. The item should say Kept on this device, not Sent for review. Do not select Send this report yet.

After the organizer confirms that held state, query Supabase for the exact comment and confirm no hosted row. Only then ask the organizer to explicitly resume the same item with Send this report; verify one receipt with target sense, the selected text, dataset and sense revision. This sequence tests both hold/resume behavior and the meaning-context portion of TF-07. A pre-test read-only query found zero matching rows; this baseline alone does not verify holding. No report content should be altered or removed to make the check pass.

### Hold phase verified; resume next

The organizer confirms TESTFLIGHT-HOLD-01 remains Kept on this device after reconnecting and restarting, without choosing Send this report. The subsequent hosted count is zero. This verifies the hold phase for the reported scenario; it does not yet verify resume.

While online, open Your reports, find that same held item and tap Send this report once. Wait for Sent for review; if sending fails, retain the same item and use Retry queued reports instead of creating a replacement. Report the visible state so Codex can check one hosted row and the meaning target/context.

### Actual held comment and two received reports

The organizer clarified after resuming that the actual comment was `test`, not TESTFLIGHT-HOLD-01. The earlier zero-row checks therefore did not verify absence of the actual held item. A new query finds two case-insensitive trimmed test matches with different IDs and device creation times:

- b3fa5374-e27c-4766-9510-1a5677a50d2e: device creation 14:55:56, server receipt 14:55:58, November 13 Mexico City time.
- 42076be9-692d-4c75-a1f2-610e0c70a1e2: device creation 14:56:14, server receipt 14:58:22, same date/timezone.

Both target the correct Form I meaning, to write, revision 1. Do not claim exactly one new report or a retry defect yet: the organizer has been asked whether these were intentionally separate drafts and whether Your reports shows two items. Keep both rows intact. Generated-cell context remains untested.

## Next independent lookup test

On build 4, type `كَتَبَ` and look it up; it should open the same root as `كتب`. Enter `كت` and look it up; it should request three Arabic root letters. Enter `ززز` and look it up; it should show the missing-sample entry explanation without invented meanings or claims that the root cannot exist. Return to a known-root shortcut and confirm normal navigation still works. These checks do not resolve the report identity question.

### Two intended reports confirmed

The organizer confirms creating the two test reports separately. The two distinct hosted IDs are expected, so the duplicate concern is resolved without a code change. Hold persistence and explicit resume pass by user report, and the meaning receipts are independently verified. The earlier absence query still did not target the actual held comment; do not retroactively claim independent server-absence evidence. Continue with the three lookup cases above.
