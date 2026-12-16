# Community submissions and expert review

Work in progress; version 1.0 (6) is signed and exported, but upload needs the existing Apple account refreshed in Xcode. See COMMUNITY_BETA_RELEASE.md for the actual failure and retry handoff.

## Runtime

- `backend/review_schema.sql`: deployed to Juthoor via Supabase Vydrio. Learner and agent submissions enter `translation_submissions`; only expert-approved submissions enter `published_translations`.
- `portal/`: contributor forms, confirmed-email expert applications, expert queue, admin onboarding/suspension, submission reversals and audit history. Uses only the existing public client configuration. Passwords are never stored; sessions are tab-scoped.
- Native Community tab: approved public meanings and a new-translation form. Existing offline dictionary and issue reports remain available. Expert/admin registration and review use the portal link.
- `python3 scripts/check-review-db.py`: isolated PostgreSQL checks for identity, ownership, grants, revocation, stale decisions, self-review, publication, withdrawal and audit history.

## Identity and moderation

Email signup and confirmation precede expert applications. Only admins can approve or suspend expert access. Applicants cannot grant themselves roles. Trust is stored in private database rows, not editable user metadata. Expert suspension takes effect on the next request even if the user's access token remains valid. Experts cannot review their own submissions. Review decisions lock the submission and check its version; admins can reverse decisions and unpublish with an audit note. Ordinary contributors can read only their own submissions. Public readers see only approved entries.

The first admin must be bootstrapped by the database owner after the organizer has registered and confirmed an account. No email address or existing anonymous report identity is silently promoted. Once that account exists, verify its confirmed Auth user ID before inserting the first admin role into `review_private.members`. Additional experts are managed through the admin page.

## PDF agent

The worker uses ordinary anonymous Supabase authentication and the same `submit_translation` RPC as learners. It cannot approve, review, onboard experts or write public translations. Its private `agent` marker increases the daily submission allowance without granting review access. Tokens are stored in ignored `.content-agent/review-session.json` with mode 0600. Stable submission UUIDs and local receipts prevent duplicates after a crash or timeout.

```sh
python3 tools/content_agent/review_worker.py --identity
python3 tools/content_agent/review_worker.py          # sync extracted candidates only
python3 tools/content_agent/review_worker.py --extract --max-pages 941
bash scripts/content-agent.sh status
bash scripts/content-agent.sh coverage --output .content-agent/coverage.json
```

Every one of the 941 PDF pages is queued under the current extraction prompt. The process runs serially and submits each successfully extracted batch for review. Source page, PDF fingerprint, literal evidence and proposed metadata are preserved. Ambiguous OCR, noun-only/non-triliteral entries and unprinted derived verb headwords can be skipped; skips and rejected candidates remain in local job audit records. A completed page is not a claim of exhaustive dictionary coverage. Three consecutive extraction/sync failures stop the process for inspection. No local `publish` or expert review call is made by this worker.

The background run's PID and log are `.content-agent/review-worker.pid` and `.content-agent/review-worker.log`. Verify the actual process with `ps` before treating it as running; a PID file alone is not proof. Retrying failed pages is explicit through the existing content-agent CLI. The supplied PDF is still the user's local reference and full page images/text remain ignored.

## Remaining verification

The portal is deployed at https://lrnzbr.github.io/ArabicRootConjugator/portal/. Isolated authenticated browser workflows, signed native delivery/recovery, concurrent moderation and quota checks have passed as detailed below. Production confirmation-email delivery, the organizer's confirmed admin bootstrap, the full PDF pass with skip/quarantine accounting, and distribution of the native changes remain unfinished. The existing TestFlight 1.0 (5) predates these native features.


## Scale and recovery verification

Public dictionary browsing uses `search_published_translations` for literal, parameterized search across the complete approved database. Portal and native community views use bounded pages rather than silently limiting the dictionary to the first 1,000 records. Portal expert/application/submission queues also paginate with stable sort order. `portal/data.mjs` and its Node tests cover crossing page boundaries, ownership-filter preservation and malformed browser session recovery.

`tests/test_review_sync.py` verifies that ambiguous network failures resend the same ID and source payload, completed receipts prevent duplicate sends, a wrong receipt is not recorded, and local rejection never invokes a publication/review endpoint. PostgreSQL tests additionally race two reviewers and two submissions for the final daily quota slot; only one decision or slot succeeds. Live Data API checks verify the agent has no expert/admin access and cannot apply for expertise through anonymous Auth. Public search is available without sign-in.


The extraction validator now preserves a printed Arabic entry when the source omits Latin transliteration. Missing transcription stays empty and the detail UI says “Transliteration not recorded”; no Latin form is invented. Saved quarantined model results can be revalidated against the corrected rules without paying for another extraction. The first recovery restored five candidates, which entered the same expert-review queue. Future worker SIGTERM requests finish the active page and its submission sync before stopping, so upgrades can resume cleanly.


## Native runtime verification

The iPhone 17e simulator's Community screen and new-translation navigation were exercised through accessibility-driven controls. Root and lemma accepted Arabic text, missing evidence kept Send disabled, and a sourced جلس / “To sit” suggestion reached “Sent for expert review” after filling every required field. The native form now gives each field an explicit accessibility label and shows the actual category of connection/authentication error rather than one generic failure message.

Use a signed simulator build for authentication/Keychain runtime tests. `scripts/build-ios.sh` remains an unsigned compile baseline; its artifact is not proof that authentication works. A fresh `xcodebuild` simulator build with `CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=-` was installed for the successful runtime test. Do not add device-only entitlements to a simulator app. No Keychain data or earlier reports were deleted for the test.


Live native receipt: `ecf40346-afb7-458c-84b8-1aecf742c849`, root/lemma جلس, English translation “To sit”, status pending. A pre-test query found zero matches for the unique evidence marker; the later query found exactly one. It is absent from the public table. This confirms native submission, not expert approval or publication. No production content was approved merely for testing.


## Authenticated browser workflow verification (isolated)

The actual portal passed 113 browser actions against a disposable PostgreSQL database containing the production review schemas and RLS rules. Covered: contributor submission and pending status; signup/confirmation UI; expert application; denied expert access before approval; admin onboarding; expert approval and public appearance; rejection without publication; admin withdrawal; expert suspension and subsequent loss of review access; audit visibility. The final isolated database contained two submissions, zero published translations after withdrawal/rejection, one suspended expert application, and five audit events.

Auth is synthetic in this harness: it verifies UI contracts and real database permissions but does not verify production confirmation-email delivery. No production roles, applications or approvals were created by this test. The organizer's confirmed account and first admin bootstrap remain required for production expert onboarding.

To reproduce from a fresh fixture:

```sh
python3 tools/review/qa_server.py --port 8768
# In another terminal, create an Orca browser tab for http://127.0.0.1:8768/portal/.
python3 scripts/check-review-browser.py --page BROWSER_PAGE_ID --port 8768
```

The QA server binds only to 127.0.0.1, serves only the portal assets and a synthetic configuration, and uses a disposable network-isolated Docker PostgreSQL container. It never contacts Supabase or sends email. Synthetic accounts end in `@review.test`; their local-only password is printed at startup. Stop the server with Ctrl-C or SIGTERM to remove the container. Never point the browser test at the production portal; every input action includes a localhost URL guard.


## Backend hardening

Apply bootstrap SQL in this order for a fresh environment: `backend/review_schema.sql`, `backend/review_search.sql`, `backend/review_hardening.sql`. All three are deployed to Juthoor. The public review RPC signatures stay unchanged, but their wrappers are SECURITY INVOKER; guarded privileged implementations live in `review_private`. Both layers restrict execution to authenticated callers and private implementations continue to enforce UID, confirmed-account and trusted-role checks. RLS identity/role predicates use scalar subqueries so they can be evaluated once per query rather than once per row.

The hardened schema passes 56 PostgreSQL checks, including absence of SECURITY DEFINER review functions in the public schema and denial of anonymous calls to public/private identity RPCs. Live checks confirm the PDF contributor retains agent-only access. Post-deployment advisors no longer report public privileged RPCs or per-row Auth initialization. Remaining generic anonymous-access notices reflect intended owner-scoped contributor reads or confirmed-role checks, not anonymous expert access; leaked-password protection is a separate Auth configuration notice. See [Supabase RLS advisor](https://supabase.com/docs/guides/database/database-advisors?queryGroups=lint&lint=0012_auth_allow_anonymous_sign_ins) and [password protection](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection).


A fresh isolated browser regression against the hardened schema passed all 114 actions (the initial snapshot plus the full contributor/signup/admin/expert/public workflow). The QA server and disposable container were then stopped. Production email delivery and the organizer's first admin activation remain unverified and require the organizer's confirmed account.


## Submission durability

Native suggestions are saved atomically before sending and remain in Community → Your suggestions across relaunches. Failed sends retry the original immutable ID/text; corrupt or duplicate-ID archives remain untouched for recovery. Confirmed receipt status is saved to the same archive. Report and translation outboxes share one authentication actor so competing refreshes cannot rotate the same saved session independently.

The portal similarly keeps an account/project-scoped pending suggestion in local storage before sending. If a response is lost, navigating or reloading restores the locked original payload and retry control. The saved record clears only after a confirmed matching submission receipt. Expert application data is private to its applicant and administrators; approved translation/source details are public, as the UI explains.

Native archive tests pass 11 persistence/recovery checks; portal tests cover immutable retry bodies and corrupt-storage preservation. An isolated 121-action browser regression deliberately returned an error after a real database commit, reloaded the page and retried: exactly one matching submission remained. The full signup/onboarding/approval/rejection/withdrawal/suspension workflow passed afterward. No production approval or expert role was used for these tests.


The native persistence test also ran on a signed iPhone 17e simulator: the app was terminated immediately after saving suggestion `cb7de08d-ae6a-4913-ae92-0e71e6e43fe7`, while its submitted flag was false. After relaunch the inbox showed the original جلس / “To sit down” suggestion waiting to send. Retrying retained that ID; exactly one matching hosted pending row was verified, it remained absent from public translations, and confirmed delivery persisted in the native archive. This is a simulator result, not a TestFlight installation test.

Production Auth settings were checked read-only: email signup and anonymous signup are enabled, email confirmation is required, and signup is not disabled. Actual confirmation-email delivery remains unverified; no email was sent merely to claim that check passed.


## Homographs and incomplete morphology

The local candidate store preserves separate printed occurrences/readings of the same unvocalized lemma, including numbered homographs. New variants are linked to their earlier candidate instead of replacing it; exact replays remain idempotent, while inconsistent reruns of the same occurrence stay quarantined. Optional extracted vowel pairs outside the six supported regular Form I classes do not discard an otherwise sourced word: the regular class stays unset and the original proposal is retained as an explicit expert-review warning. This never enables regular conjugation from an unsupported class.

New review payloads include the printed-headword quote, extraction notes, related occurrence and morphology warnings. A per-candidate format ledger retains the original payload/UUID scheme for previously submitted candidates, so this additional context does not duplicate or silently replace existing submissions. Older submissions keep their original evidence.

Revalidating saved results recovered four candidates (three distinct source occurrences plus one with unsupported optional morphology). A separate literal quote-spacing correction recovered another candidate after comparing PDF page 49 and its text layer; the raw model output was retained and the repair recorded in the local audit. All recovered meanings entered pending expert review rather than public publication.


## Coverage and organizer handoff

`bash scripts/content-agent.sh coverage --output .content-agent/coverage.json` produces a consistent local snapshot. It counts pages only under the current prompt, separately identifies earlier jobs, lists unqueued/failed/quarantined pages, retains the latest skip reasons per page, and distinguishes local candidate decisions from hosted expert approval. Finishing the page queue does not certify exhaustive dictionary coverage. The report includes local receipt totals; verify live Supabase independently when auditing delivery. Keep the generated report with ignored private job artifacts.

The organizer must register at the portal, follow the confirmation email, and provide the registered email address (never the password) so the confirmed Auth identity can be verified before first-admin activation. No backend key or GitHub integration change is needed for ordinary contributions. After activation, expert applicants register and submit qualifications through Become an expert; the organizer approves them through Admin.

A second source-quote repair on PDF page 89 removed an extra tatweel after checking the rendered page and registered text. The unchanged raw extraction and repair audit were retained. The recovered meaning remains subject to expert review.


### Auth delivery configuration still to verify

The Supabase backend connector does not expose Auth URL/SMTP configuration. A dashboard inspection reached its sign-in page, so these settings have **not** been verified or changed:

- In [Authentication → URL Configuration](https://supabase.com/dashboard/project/jxdwebvhkcvlicskwykx/auth/url-configuration), set the Site URL to `https://lrnzbr.github.io/ArabicRootConjugator/portal/` and allow that exact redirect URL. This is the confirmation-email destination for the current password signup flow.
- In [Authentication → SMTP Settings](https://supabase.com/dashboard/project/jxdwebvhkcvlicskwykx/auth/smtp), verify a mail provider is configured before inviting experts outside the Supabase project team. The built-in mail service is restricted to team addresses; provider credentials belong in Supabase, never in this repository or chat.
- Keep email confirmation enabled. Register the organizer through the portal, confirm the email, and sign in. Then verify actual delivery and destination before onboarding another expert.

These requirements follow the current [Supabase redirect documentation](https://supabase.com/docs/guides/auth/redirect-urls) and [SMTP documentation](https://supabase.com/docs/guides/auth/auth-smtp). A fresh authenticated dashboard session lets the assistant inspect/change the URL settings; setting up a new mail provider may require the organizer's domain/provider access.

The portal removes confirmation access/refresh tokens and error fragments from its address bar, then asks for normal password sign-in. It does not trust a session supplied through a URL fragment. Synthetic return-link tests verify URL cleanup and that untrusted error descriptions are not displayed.
