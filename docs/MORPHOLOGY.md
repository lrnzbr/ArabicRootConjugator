# Sound Form I conjugation

The native app and browser now expose an **Explore conjugation** panel for supported sound Form I entries. The current seed enables it for كَتَبَ and عَلِمَ. It shows active past, imperfect indicative/subjunctive/jussive, and direct imperative forms. Generated rows are explicitly unreviewed, and the original three stored forms remain visible above the panel.

## Inputs and limits

`SoundFormIMorphologyProvider` requires an existing, non-rejected lexeme, three canonical sound consonants, Form I, an explicit perfect/imperfect vowel pair, and a fully vocalized citation lemma matching that pair. Supported pairs are a–u, a–i, a–a, i–a, i–i and u–u. It never infers the imperfect vowel from the root or creates dictionary meanings.

The provider covers fourteen pronoun rows for the past and each supported imperfect mood, plus six imperative rows: 62 cells per supported lexeme. The two second-person dual rows intentionally share their surface. First-person gender uses `common`; other pronouns use masculine/feminine, matching the existing schema.

Hollow, assimilated, defective, doubled, hamzated and mixed weak roots return an explicit unsupported explanation when a stored cell is unavailable. Derived forms, passive voice, energetic mood, inconsistent lemmas and missing vowel classes are outside this rule set. First-person dual and non-second-person direct imperative requests return `notApplicable` with a reason. Unsupported generation is not a claim that a grammatical form or a lexical word does not exist.

## Exceptions, provenance and versions

1. Stored lexical overrides take precedence, including alternative surfaces and explicit unavailable cells.
2. Imported cells take precedence over rules, including the pilot's explicitly unrecorded present/imperative cells.
3. Remaining supported cells are generated from the current inputs with version `sound-form-i-active-1.0.0` and `needsReview` status. Generated output never gains an independent dictionary citation or approval merely by matching a rule.

The runtime provider recomputes rule output instead of reusing an old generated cache. A rejected generated cell from the current version is held for editorial review rather than silently recreated. The separate `StoredMorphologyProvider` still inspects archived generated records under its existing override/import/generation precedence.

Canonical JSON stays at schema version 2. No generated records were added to the bundled seed or the imported lexicon. Both browser projections now include conjugation sections computed by the shared Swift provider. The browser renders those results without a second JavaScript morphology engine.

## Verification and editorial handoff

`bash scripts/check.sh` runs 597 morphology checks in addition to the existing 85 model checks and 20 importer tests. There are 136 independent expected forms: two complete paradigms for كتب and علم, plus headword/present/imperative samples for ضرب, فتح, حسب and كرم. The expected forms were transcribed from external tables, not generated from the implementation. All six vowel pairs are covered, but only the first two have complete independent paradigm comparisons.

The checks cover suffixes and prefixes, feminine plural behavior across moods, loss of indicative nūn, plural alif, initial imperative vowels, alternative lexical exceptions, explicit missing cells, rejected roots, old caches, unsupported grammar and generated-record validation/round trips. Human Arabic review remains pending.

- [Review worksheet: 136 forms](../tests/fixtures/sound-form-i-review.csv)
- [Independent expectations and reference links](../tests/fixtures/sound-form-i-benchmark.json)
- [Benchmark attribution and local license](../tests/fixtures/SOUND_FORM_I_NOTICE.md)
- [Imported meaning review worksheet](../data/pilot/review.csv)

Rebuild the worksheet with `python3 scripts/export-morphology-review.py`. The CSV is an editorial export; editing it does not automatically approve or import records. Friends can now flag forms and meanings through the [connected in-app feedback flow](FEEDBACK_BETA.md). Corrections and review coverage still need to be recorded before entries are labeled approved. Review the remaining irregular fixtures before implementing their rules.

## Typed root lookup

Both interfaces now accept a typed Arabic root and offer local prefix suggestions. `RootSearchIndex` indexes canonical root keys and explicit dictionary aliases. Matching normalizes compatibility presentation forms, removes vowel marks, tatweel, whitespace and middle-dot separators, and preserves meaningful hamza and weak-letter distinctions. Thus `كَـتَبَ` finds كتب; أكل resolves to ءكل only where that alias exists. اكل, إكل, رمى and رمي are not globally collapsed into each other.

Twenty-four shared input fixtures run through Swift and JavaScript implementations, alongside alias, ambiguity and suggestion checks. Invalid input produces a readable instruction; an unknown three-letter root opens the existing missing-entry state. This is root search, not automatic analysis of arbitrary inflected Arabic words.
