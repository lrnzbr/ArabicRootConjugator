# Community submissions and expert review

Work in progress; this workflow is not yet a distributed TestFlight build.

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
```

Every one of the 941 PDF pages is queued under the current extraction prompt. The process runs serially and submits each successfully extracted batch for review. Source page, PDF fingerprint, literal evidence and proposed metadata are preserved. Ambiguous OCR, noun-only/non-triliteral entries and unprinted derived verb headwords can be skipped; skips and rejected candidates remain in local job audit records. A completed page is not a claim of exhaustive dictionary coverage. Three consecutive extraction/sync failures stop the process for inspection. No local `publish` or expert review call is made by this worker.

The background run's PID and log are `.content-agent/review-worker.pid` and `.content-agent/review-worker.log`. Verify the actual process with `ps` before treating it as running; a PID file alone is not proof. Retrying failed pages is explicit through the existing content-agent CLI. The supplied PDF is still the user's local reference and full page images/text remain ignored.

## Remaining verification

The portal is deployed at https://lrnzbr.github.io/ArabicRootConjugator/portal/ and its public landing/account controls were checked in a browser. Authenticated signup/review/admin walkthroughs, bootstrap of the organizer's confirmed admin account, native runtime tests, complete PDF processing/skip accounting, and larger/concurrent moderation tests remain required. No completion of the full feature goal is claimed yet.
