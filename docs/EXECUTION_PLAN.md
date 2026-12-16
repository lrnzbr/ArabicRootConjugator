# Awzaan Execution Plan

Build an approachable Arabic root dictionary for learners. Keep dictionary evidence separate from morphology rules: a possible pattern is not proof of an attested word or a particular meaning. The first release should focus on Modern Standard Arabic and work offline for core lookup.

## Completed preliminary work

- [x] Inspect the original SwiftUI app and retain its Xcode project.
- [x] Use Mobbin references to establish the picker and dictionary detail hierarchy.
- [x] Build the Explore, Root family, Verb detail, Saved roots and Field notes UI.
- [x] Provide an interactive browser companion for immediate review.
- [x] Add a shared seed dictionary with three roots, seven entries, examples and a hollow-root case.
- [x] Replace generated-looking dictionary words with explicit lexical entries and unknown states.
- [x] Add persistent root bookmarks and a clearly labeled local voting preview.
- [x] Validate model data and check browser interactions at desktop and phone widths.

## Local content-agent milestone — 2026-12-12

- [x] Index the supplied 941-page PDF locally and run two real extraction jobs through the existing Codex account.
- [x] Add six roots and twelve meanings as cited drafts; local app totals are nine roots, thirteen lexemes and nineteen senses.
- [x] Build a resumable, bounded queue with validation, quarantine, explicit review, idempotency, audit history and publication backups.
- [x] Add open metadata dimensions and scoped evidence/review claims with extensible JSON details and corpus requirements for frequency.
- [x] Deploy and import a private PostgreSQL lexical catalog through Supabase Vydrio; preserve the feedback reports.
- [x] Add searchable root browsing and usage badges; pass model/worker/database checks and simulator builds.
- [ ] Review the initial content in the app, then expand in inspected batches.
- [ ] Add licensed frequency and current media/dialect evidence as metadata packages.
- [ ] Build the editor moderation UI and evaluate optional semantic retrieval.
- [ ] Prepare and distribute a new TestFlight build after reviewing this local milestone.

See [Content agent](CONTENT_AGENT.md) for runnable commands, architecture and verification.

## Current progress

- Task 1: The simulator build now passes using the installed Xcode 27.1 through its explicit developer path. Native launch, root selection, detail navigation, hollow-root surfaces and saved-root collection checks pass on iPhone 17e. Large iPhone, iPad and complete accessibility checks remain pending.
- Task 2: Source comparison and reuse-term research are complete in [Dictionary sources](DICTIONARY_SOURCES.md). Two modern seed senses now have pinned references. A separate Wiktionary pilot includes attribution, contributor histories, modification notices and a local license copy. Arabic editorial review remains pending.
- Task 3: Implemented the version 2 model, validated importer, legacy migration and shared UI projection. Eighty-five checks cover irregular classes, alternative surfaces, missing data, provenance, proposals and rejected imports. See [Data model](DATA_MODEL.md).
- Task 4: Implemented active sound Form I rules for all six explicit vowel pairs, with 62 paradigm cells, stored exceptions and unavailable-cell precedence. Both interfaces expose the shared results. There are 597 morphology checks, including 136 independent expected forms; Arabic editorial approval and broader irregular rules remain pending. See [Morphology and review handoff](MORPHOLOGY.md).
- Task 5: Added typed root lookup, indexed canonical keys and explicit aliases, compatibility/diacritic normalization and prefix suggestions to both interfaces. Fifty-seven Swift and sixty JavaScript checks cover the shared input contract. The reviewed 100-root collection, update/rollback packaging and related nouns remain pending.
- Task 6: The native root wheels now expose named root positions, selected Arabic values and adjustable accessibility controls. A complete spoken VoiceOver and Dynamic Type pass remains pending.
- Task 8 preparation: The Awzaan display identity, opaque 1024px icon, first-run onboarding, beta support/privacy copy, Apple privacy manifest and export-compliance declaration are in place. Bundle ID `dev.lorenzobrown.ArabicRootTranslator` and support address `lorenzo@vydr.io` are confirmed. CAPTCHA is deliberately deferred for the invitation-only friends beta because enabling it also requires a native challenge-token flow. A fresh Release archive and local App Store Connect distribution export succeed; build 3 is uploaded, processed, and **Ready to Submit** in TestFlight. The organizer is already installed through TestFlight; build 4 is uploaded by user report and its device regression is pending. See [Learner beta release](BETA_RELEASE.md).
- Content pilot: Completed a reproducible import of 6 roots, 8 lexemes and 23 draft senses from pinned Wiktionary revisions. Twenty adapter checks supplement the 85 model checks. Four ambiguous items are deferred, and the pilot is available separately in the browser. See [Pilot import and editorial handoff](PILOT_IMPORT.md).

**Review approach:** the user prefers friends to flag inconsistencies directly in the app. The issue-report UI, persistent outbox, anonymous Supabase client and hosted RLS schema are implemented; local policy checks, hosted isolation/quota checks and signed native delivery/retry checks pass. See [Feedback beta setup](FEEDBACK_BETA.md).

**Next gate:** the organizer has installed **1.0 (4)** and confirms that selector letters are separated at normal and largest text sizes, root shortcuts work, and Conjugate opens the selected root. The build 3 selector defect is resolved by user-reported device results, retained alongside the original screenshot. The organizer also confirms correct VoiceOver announcements, working wheel adjustments and restored focus after closing the report sheet. The organizer clarified that the held comment was test, so the earlier TESTFLIGHT-HOLD-01 absence query did not verify the actual item. Two test reports with distinct IDs/device creation times have arrived, both with correct meaning context. The organizer confirms creating those two drafts intentionally: two intended reports match two hosted IDs, resolving the duplicate concern. Hold/resume passes by user report with hosted meaning receipts verified; the original actual-comment absence check was not independently captured. Next run typed vocalized-root and invalid/missing-input checks. Broader detail/conjugation/report-sheet larger-text coverage and the remaining device cases are still pending. Offline saved-root use passes by user report, and its earlier `Testflight message` report was verified once in Supabase with the expected stored-cell context. Meaning/generated-cell reporting still needs device coverage. Reuse the organizer's existing tester enrollment; external friends testing is deferred. See [TestFlight setup and device checks](TESTFLIGHT_SETUP.md).

## Sequential implementation tasks

Execute these in order. Each task ends with a reviewable deliverable and a completion check.

### 1 Establish the native build baseline

Build and launch the current SwiftUI scheme in full Xcode. Exercise the same root lookup, hollow-root detail, saved-root and unknown-root flows as the browser preview. Check a small iPhone, a large iPhone and iPad. Remove or replace the disconnected historical mood and pronoun screens once their replacement flow is ready.

**Complete when:** a clean simulator build succeeds, navigation works on device sizes, and VoiceOver can identify each root position. The active system developer directory points to Command Line Tools, but full Xcode and simulator SDKs are installed. Use the explicit Xcode developer directory for builds.

### 2 Select dictionary content and review the seed entries

Choose content we can redistribute, or arrange permission for a specific dictionary edition. Have an Arabic editor verify the seven seed entries, vowel marks, English senses, register, prepositions and original examples. Add a modern dictionary citation for the correspondence and subscription senses of كتب; a Quranic root reference alone does not establish those senses. Decide whether the initial learners need transliteration always visible or as a setting.

**Complete when:** each seed sense has an identified source, reuse status, reviewer and review date. Keep the Hans Wehr influence at the level of root organization until content rights are established.

### 3 Expand the lexical model and importer

Separate Root, Lexeme, Sense, InflectedForm, Example and Source records with stable identifiers. A root can have several lexical classes, and Form I can have multiple vowel classes and meanings. Store form availability independently from content review: unreviewed, attested and explicitly unattested within a named source are different states. Record language variety and register per sense.

Keep editorial translations and community proposals separate. Provide a versioned JSON importer with duplicate, root-letter, form-number and provenance checks. Preserve the current seed data through migration.

**Complete when:** the importer round-trips sound, hollow, assimilated, defective, doubled, hamzated and mixed weak cases without losing overrides or source history. Missing data never becomes an assertion of nonexistence.

### 4 Build morphology with explicit overrides

Implement vowel classes and inflection rules behind a stable service interface. Cover the pronoun, person, number, gender, tense, mood and voice combinations as separate dimensions; future marking and imperative behavior need appropriate handling. Store explicit lexical exceptions before applying regular rules, including hollow stem shortening and hamza orthography.

Do not expose every generated pattern as a dictionary entry. Only attested lexemes receive meanings. Unavailable paradigm cells should say why they are unavailable rather than guess.

**Complete when:** an editor-approved regression set covers each root class, all supported pronouns, sound and irregular imperatives, Form VIII assimilation and defective endings. Compare against an independent reference, not just the engine's own templates.

### 5 Ship a useful offline dictionary

Import an initial reviewed collection of about 100 frequent roots, with attested forms, useful English senses and at least one reviewed sentence per included sense. Add indexed root search, typed Arabic lookup, optional transliteration, diacritic display and related nouns. Normalize presentation forms, tatweel and vowel marks while preserving meaningful root consonant distinctions. Offer learner aliases for hamza-bearing spellings without silently changing identity.

**Complete when:** the collection works in airplane mode, updates have a version and rollback path, all entries retain provenance, and failed searches offer useful alternatives. Include practical examples beyond literary or religious contexts.

### 6 Add learning interactions and finish accessibility

Add audio with an identified source and a visible unavailable state. Introduce saved-word review and a small exercise connecting related forms. Check Arabic shaping, mixed direction text, diacritics, Dynamic Type, contrast, VoiceOver order and reduced motion. Present vowel changes and lexical exceptions as part of the learning explanation.

**Complete when:** a learner can find a root, compare forms, hear or read an example and save it without assistance. Conduct short sessions with beginning and intermediate learners before adding streaks or other engagement features.

### 7 Implement online proposals and voting

The first part of this task has been brought forward for the friends beta: contextual issue reports, their offline queue and the hosted Supabase connection are built and verified through both the live Data API and the signed native UI. Account-based voting and moderation/editorial publication remain separate steps.

Choose the backend and authentication approach after the offline data contract is stable. Add translation proposals, source links, report reasons and an editorial moderation queue. Scope each vote to a specific sense or translation revision, not a whole root. Store one current vote per account and proposal; make vote changes and removal idempotent. Add request validation, access controls and abuse limits.

Use scores to inform review. Community popularity should not silently replace a verified translation. Browsing should still work without an account, and network failure must not discard a user's draft.

**Complete when:** two test accounts can propose, vote, change and remove a vote with consistent totals; duplicate retries cannot inflate counts; users cannot edit someone else's contribution; moderators can approve or reject with an audit trail.

### 8 Prepare a learner beta

Finish app identity, icon, onboarding and support information. Test offline use, dictionary updates, schema migrations, account recovery and contribution deletion if accounts are included. Prepare privacy disclosures around the features actually implemented. Run TestFlight sessions with learners and Arabic reviewers.

**Complete when:** there are no unresolved critical language or navigation defects, release data has review coverage, and the beta answers whether the root wheels help learners discover and retain vocabulary.

## Decisions needed later

The preliminary UI does not need these decisions to be reviewed. Before the corresponding implementation step, settle the content source and editor, the breadth of Modern Standard Arabic coverage, whether dialects are a later collection, and the online hosting and sign-in model. Awzaan is the selected product name and remains independent of the data model and stable internal identifiers.


## Community-review workflow milestone (active)

- [x] Native translation suggestions with save-before-send and a persistent retry inbox.
- [x] Public, paginated expert-approved community meanings in native and browser clients.
- [x] Hosted expert signup/application, review queue, admin onboarding/suspension/reversals and audit history.
- [x] Deployed owner-scoped RLS and private guarded review implementations behind public invoker RPCs.
- [x] PDF worker queues every page and submits through a contributor account without review permissions.
- [x] Isolated end-to-end browser approval/rejection/publication/withdrawal tests, including a lost receipt and reload retry; native crash/relaunch/retry verified against a pending hosted submission.
- [ ] Finish the full PDF pass and inspect failed/skipped/quarantined coverage.
- [ ] Confirm organizer registration/email delivery, bootstrap the first admin and verify production expert onboarding.
- [ ] Distribute the native changes after the workflow is ready for the next tester round.

The full feature goal remains active while PDF processing and production identity setup are unfinished. See EXPERT_REVIEW.md for authoritative verification and limits.
