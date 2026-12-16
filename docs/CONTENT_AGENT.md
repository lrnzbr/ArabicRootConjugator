# Local dictionary content agent

Implemented 2026-12-12. Run from the repository root. Requires macOS (PDFKit), Python 3, Xcode command-line Swift tools and a signed-in `codex` CLI. Extraction uses the existing Codex account; it sends the selected page images and extracted text to Codex. No separate OpenAI API key is required. No service key is bundled in the app.

## Current result

The supplied **Hans Wehr Searchable PDF.pdf** contains 941 PDF pages, all indexed locally. Two actual extraction jobs (PDF positions 111 and 236) produced six draft roots: جلس، جلط، جلم، درد، درز، درس. These add six lexemes and twelve senses to the original seed. The local native app and default browser now contain **9 roots, 13 lexemes, 19 senses and 27 stored inflection records**. They are pending Arabic editorial review, not a reviewed dictionary release. Missing examples and unrecorded paradigms stay empty. The existing regular Form I generator still requires its explicit vowel class and a matching vocalized lemma; the agent does not invent missing vowel marks.

The initial pages supplied no safe verb-scoped usage labels. There are **13 taxonomy definitions and zero asserted usage labels** in this batch. Synthetic tests exercise custom labels, slang, frequency and nested details without presenting them as dictionary facts. `coll.` can mean collective; neither that abbreviation nor a regional label on a neighboring noun establishes colloquial or regional verb usage.

The PDF's SHA-256 is `0301b1dbc40b2531a2a2280b0258c8710d7b232194e4f4960469a64198781825`. This copy has no usable edition or licensing front matter. Source reuse status remains `unresolved`. Its file, complete OCR text, model prompts and extraction logs stay in ignored local state; only the small validated lexical batch and its citations are included in the app. No TestFlight upload is performed by this worker.

## Run another bounded batch

```sh
bash scripts/content-agent.sh status
bash scripts/content-agent.sh register "$HOME/Downloads/Hans Wehr Searchable PDF.pdf" --title "Hans Wehr - user-provided searchable PDF (edition unverified)"
# Use the source ID/hash returned by register; the registered source title is immutable.
bash scripts/content-agent.sh find 'درس' --limit 5
bash scripts/content-agent.sh enqueue --source 0301b1dbc40b2531a2a2280b0258c8710d7b232194e4f4960469a64198781825 --pages 393,583
bash scripts/content-agent.sh run --max-pages 2
bash scripts/content-agent.sh candidates --root درس
bash scripts/content-agent.sh export --include-pending
bash scripts/content-agent.sh publish --include-pending
```

For the already-registered PDF, start at `status`; use the exact existing title printed there/in SQLite if re-registering after relocation. `register` never rewrites an existing source's title or reuse status. `--pages` accepts comma-separated positions and ranges, numbered from 1 in the PDF. A neighboring page is context only. A page is not a promise of complete verb coverage: unprinted derived headwords, unclear OCR, nouns and non-triliteral entries are skipped with reasons.

`run` processes three pages by default, at most 100 per invocation, serially. It stops at the batch limit; there is no scheduled or perpetual background process. Queued jobs remain available for the next run. It never modifies app resources. `export` and `publish` exclude pending candidates unless `--include-pending` is supplied. `publish` updates the native resource and browser projection together after canonical Swift validation, preserving exact previous bytes under `.content-agent/backups/` and restoring them on an ordinary write failure. A sudden process/machine failure can be recovered from those backups. It does not build or distribute a release.

The base defaults to the preserved original `data/seed/lexicon.json`, so rejecting an earlier agent candidate removes it from the next publication. Curated manual additions should go into a maintained base document, passed consistently with `--base PATH`. Do not use a previously generated publication as a base when expecting rejected candidates to disappear.

## Resume, inspect and review

Local state is `.content-agent/content.sqlite3` (SQLite WAL, foreign keys), with private extracted pages, job directories and an audit log. `--state PATH` before the subcommand selects a different store. Back up this folder to retain the queue, candidate review history and source identity; it is intentionally not committed.

- Enqueueing the same source/page/prompt fingerprint twice creates one job. Candidate identities include the source, root, lemma, form and vowel class. Replays do not duplicate records or silently overwrite conflicting output.
- An OS lock prevents two workers using the same store. On restart, abandoned running jobs are requeued. Completed jobs stay completed. A failed page remains failed until `retry JOB_ID`; failed batches return a nonzero exit status.
- Invalid entries are quarantined with reasons, while valid entries on the same page can survive. Check the job's `rejections` and private `result.json`, not only the command exit status. A completed page can contain skips or no valid entries.
- Changed PDF bytes fail the source fingerprint check. Register a changed file as a new source snapshot.
- Inspect source pages and meanings before accepting: `review CANDIDATE_ID --decision accepted --reviewer YOUR_ID --note 'What was checked'`. Rejection uses the same command with `rejected`. A human identity and note are required; the extraction model cannot approve records. Accepting a lexeme does not approve its separate metadata proposals.

The extractor runs `codex exec --ignore-user-config --ephemeral --sandbox read-only --output-schema ...` with web, shell, apps, plugins, hooks, MCP-providing user configuration, browser/computer tools and delegation disabled. Source text is explicitly untrusted data. Only the local deterministic process owns database and resource writes. Quotes must match registered page text. These checks establish provenance and structural validity; they do not establish Arabic editorial correctness.

## Flexible metadata

Canonical JSON remains schema version 2 with an optional versioned `metadata` envelope. Old documents still decode. `tools/content_agent/taxonomy.json` supplies starter definitions; it does not classify entries automatically.

| Dimension | Examples | Scope/evidence |
| --- | --- | --- |
| `domain` | media, politics, law, medicine | A specific meaning or example, supported by a usage source |
| `register` | slang, colloquial, poetic, literary | A sense-level usage claim, not an inference from an English gloss |
| `region` | Egypt, Levant, Iraq | Can coexist with register and domain |
| `variety` | MSA; future dialect definitions | Independent of region and register |
| `frequency` | common | Named corpus, count and total token count are required |
| New dimension | curriculum, proficiency, topic | Add namespaced definitions without a database enum migration |

Assertions have stable IDs, a target kind (`root`, `lexeme`, `sense`, `example`), target ID, term ID, origin, optional confidence, metadata-specific citations and independent review. Arbitrary nested JSON in `details` supports corpus dates, dialect identifiers, tokenization methods, ranks, difficulty scores or future observations. Confidence describes a proposal, not a probability that a usage is correct. Frequency counts also need a documented corpus scope and classification threshold; the PDF/model cannot invent them.

Create a package with `schemaVersion: 1`, optional `sources`, `terms` and `assertions`, then run:

```sh
bash scripts/content-agent.sh add-metadata /path/to/metadata-package.json
bash scripts/content-agent.sh publish --include-pending
```

Use existing `Citation`/`Review` fields; every claim needs at least one citation with `coverage: "metadata"`. A frequency claim requires `details.corpusID`, numeric `count` and positive `totalTokens` with count no greater than total. New IDs preserve contradictory or revised evidence instead of overwriting it. Claims targeting removed/rejected candidates fail validation until reconciled. Draft badges appear on the meaning screen; rejected claims are omitted. The native catalog searches root, English meaning and usage label.

## Database and vectors

Supabase/PostgreSQL remains the source of truth for maintained snapshots. `backend/content_schema.sql` creates private `lexicon_admin.sources`, `datasets`, `records`, `taxonomy_terms` and `metadata_assertions`. It stores the complete versioned canonical document plus queryable lexical records, scoped tags, JSONB details, GIN indexes and simple full-text search. Parent/term/target foreign keys prevent orphaned claims. A reused dataset version with changed content fails; identical imports are idempotent. Sources are immutable snapshots. The mobile app continues offline JSON browsing.

This schema is deployed to **Juthoor**, project `jxdwebvhkcvlicskwykx`, via **Supabase Vydrio**. The current 9-root snapshot is imported: 75 lexical records, 13 terms, zero metadata assertions. App roles (`anon`, `authenticated`, `service_role`) have no schema usage or table/function access; all five tables have RLS enabled with no client policies. The Supabase “RLS enabled, no policy” informational notices are intentional for this private catalog. The existing feedback table and its three reports were preserved. Existing anonymous-feedback/password advisories are separate from this catalog.

Prepare a validated maintenance import without placing credentials in the app:

```sh
bash scripts/content-agent.sh sync-sql ArabicRootTranslator/ArabicRootTranslator/roots.json --output .content-agent/catalog-import.sql
# Execute that file as the database owner using a maintainer SQL session.
```

`sync-sql` validates locally and emits a base64-encoded JSON function call; it does not connect or execute SQL. The importer expects a canonical-validated document, not arbitrary untrusted model JSON. Rerun it after each intended catalog publication. No secret is needed in chat.

A vector database is useful later for questions such as “verbs related to negotiating,” but exact roots and reliable dialect/register/frequency filters belong in ordinary structured columns and claims. PostgreSQL can add pgvector alongside those tables. `backend/optional_vectors.sql` is an unapplied design for model/dimension-aware embeddings linked to exact record content hashes. It prevents mixing model dimensions or retaining an embedding against changed content. There is no embedding API cost or semantic search in this release. Choose a multilingual model, evaluate Arabic retrieval against a labeled test set, then combine semantic retrieval with exact/tag/full-text filters before enabling it.

References: [Supabase JSONB](https://supabase.com/docs/guides/database/json), [pgvector](https://supabase.com/docs/guides/database/extensions/pgvector), [hybrid search](https://supabase.com/docs/guides/ai/hybrid-search), [Codex non-interactive mode](https://learn.chatgpt.com/docs/non-interactive-mode).

## Verification and next tasks

`bash scripts/check.sh` includes canonical model/morphology/search/feedback checks, metadata round-trip/validation checks, Python worker tests and native syntax parsing. `python3 scripts/check-content-db.py` runs disposable PostgreSQL 17 checks for imports, JSONB/full-text filters, malformed references, frequency evidence, rollback and client isolation. `bash scripts/build-ios.sh` builds the simulator app. None distributes a build.

1. Inspect the first batch in Browse all roots and submit contextual corrections through the existing in-app report flow.
2. Continue small, inspected extraction batches; improve the prompt/OCR handling for skipped entries before scaling across all 941 pages.
3. Add a licensed frequency corpus and contemporary media/dialect evidence as separate sourced metadata packages.
4. Build an editorial queue to reconcile friend reports and independently approve sense/usage claims.
5. Evaluate semantic retrieval only after a larger reviewed collection exists; then activate the optional vector layer.
6. Prepare a new TestFlight build after the draft content/UI is reviewed. Installed build 4 does not update itself from these local changes.
