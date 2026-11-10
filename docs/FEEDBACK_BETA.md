# In-app feedback beta

Friends can flag a meaning, a stored form, a generated conjugation cell or a missing surface directly in the app. They select an issue category, describe the inconsistency and optionally suggest a correction. Reports retain the dataset version, root, lexeme, sense revision, displayed text and exact grammar cell; generated cells also retain the rule version.

The SwiftUI app and browser companion both include this flow and a **Your reports** outbox. A report is saved on the device before sending. Successful delivery requires a matching receipt from the server. Network errors preserve the original ID for retry, and retries do not create extra reports. A queued report can be kept on-device and resumed later. Sending a report never edits the dictionary or marks generated forms as reviewed.

## Current connection status

The friends-beta backend is connected to the dedicated **Awzaan** project, `jxdwebvhkcvlicskwykx`, through the Supabase Vydrio connection. Migration `20261021222154_create_feedback_beta_schema` is applied, Anonymous Sign-Ins are enabled, and `config/feedback-config.json` contains the verified project URL and modern publishable key. No secret or service-role key is bundled in the client.

Hosted verification passed on October 22, 2026 with two distinct anonymous identities. Each identity could submit and read only its own reports; unauthenticated reads, client updates and client deletes were denied. An identical retry returned the original receipt, changed content under the same report ID was rejected, and the twenty-report rolling quota rejected the twenty-first new report. All 21 labeled smoke-test rows were removed afterward.

A separate report then completed the real SwiftUI path on an iPhone 17e simulator. The first attempt used the unsigned compile-check build and truthfully stayed queued when Keychain could not save the anonymous session. After installing a normally signed simulator build, the report survived app termination, reinstall and relaunch, retried from **Your reports**, reached Supabase with the expected root/cell context and displayed **Sent for review**. That labeled hosted row was removed after verification, leaving `public.feedback_reports` empty. Four anonymous Auth identities created by connection, isolation and native-client checks remain with no report rows.

The post-test Security Advisor has two warnings. `auth_allow_anonymous_sign_ins` is expected for this design because the `feedback_read_own` policy deliberately applies to anonymous users in the `authenticated` role and still requires `auth.uid() = reporter_id`. Leaked-password protection is disabled, but this client has no password sign-in flow. CAPTCHA will remain disabled for the small invitation-only beta: Supabase requires a provider secret and a challenge token in the anonymous sign-up request, so the native challenge flow must be built and tested before the server toggle is enabled. Reassess CAPTCHA, password protection and Auth abuse limits before a public launch. The Performance Advisor reports only a new unused partial index and the project's fixed Auth connection allocation; neither blocks the small friends beta.

## Connect a dedicated project

1. [Completed] Create the dedicated Awzaan project and enable **Anonymous Sign-Ins** under Authentication → Sign In / Providers.
2. [Completed] Inspect the project and apply [backend/schema.sql](../backend/schema.sql) through the connected Supabase tools. Test harness files under `tests/` were not applied to the hosted project.
3. [Completed] Retrieve the project API URL and modern **publishable key** and put them in [the public configuration](../config/feedback-config.json). The native build bundles this same file. Never put a `service_role` or `sb_secret_…` key in a client.
4. [Completed] Run hosted advisors and verify two-user isolation, mutation denial, duplicate retries and the per-user quota through the live Data API.
5. [Completed] Rebuild and launch the native app, send a clearly marked report through the UI, and verify failure-safe persistence, retry and app relaunch. A normally signed simulator build is required for the Keychain portion; `scripts/build-ios.sh` deliberately disables code signing and remains a compile baseline. Native distribution to friends through TestFlight is a subsequent release step; a simulator build alone is not a shareable iPhone beta.

The integration uses Supabase Auth and the Data API directly through their documented HTTP endpoints. There is no additional SDK dependency. Native tokens are kept in the iOS Keychain; browser tokens are scoped to the current origin and project. No email/password screen is required. An anonymous identity belongs to one installation/browser, so another device does not automatically share its report history.

## Database contract

`public.feedback_reports` stores untrusted suggestions with server-owned identity, creation time and moderation status. All rows have RLS enabled. Authenticated anonymous users can insert reports and read their own rows; unauthenticated clients have no access. Clients receive no update/delete grants and cannot set the reporter, server timestamp or review status.

`submit_feedback` runs as the caller with RLS, not as a privileged definer. It returns the original UUID receipt for an identical retry and rejects reuse of that ID with changed content. A trigger serializes each user's quota check with a transaction lock and permits at most 20 new reports per 24 hours. Existing receipts remain retryable at that boundary. Indexes cover ownership/history and pending moderation.

Reports enter `pending`; a project owner can inspect them in the Supabase Table Editor. `reviewed` or `dismissed` describes handling of the report, not approval of dictionary content. A moderator UI, account-based voting, contribution terms for broader public release, and an audited process for incorporating corrections remain later work.

Anonymous Auth has its own platform limits and abuse controls. A public launch requires a separate pass on those settings; this implementation targets a small friends beta. See the current [anonymous sign-in guidance](https://supabase.com/docs/guides/auth/auth-anonymous), [API-key guidance](https://supabase.com/docs/guides/getting-started/api-keys) and [RLS documentation](https://supabase.com/docs/guides/database/postgres/row-level-security).

## Checks

```sh
bash scripts/check.sh
bash scripts/build-ios.sh
bash scripts/check-feedback-db.sh
```

The first command includes 27 native context/validation/auth/retry checks and 12 JavaScript queue/network tests with simulated responses. The database command needs Docker and starts its own disposable PostgreSQL 17 container with no network or host ports, using a pinned official image digest. It stops that container on exit. Its Auth functions are test doubles; it verifies PostgreSQL permissions, RLS, data constraints, idempotency, quota boundaries and simultaneous submissions, rather than hosted Auth/JWT verification.

This separation remains deliberate: local tests provide deterministic policy coverage, while the hosted Data API and signed native-client checks verify the deployed connection end to end.
