# Awzaan Lexical Data Model

Schema version 2 replaces the flat root array with normalized lexical records. The Swift importer validates the whole document before exposing it to the app or writing a replacement file. The original three roots, seven meanings, twenty-one explicit surfaces and seven original examples are preserved through migration.

## Records and relationships

| Record | Purpose |
| --- | --- |
| Root | Three canonical consonants, stable ID, explicit learner aliases, family title, root evidence and review. |
| Lexeme | A specific verb under a root and form number, with its own lemma, Form I vowel class, evidence and attestation. Several lexemes may share a root and form number. |
| Sense | One English meaning and revision, language variety, register, prepositions, sense evidence and editorial review. Several senses may belong to one lexeme. |
| Inflected form | A grammar cell, surface variants, explicit origin, optional generator version, review and a reason when unavailable. |
| Example | An Arabic sentence tied to a specific sense, its translation, origin and separate review. |
| Source and citation | Identified reference, rights status, optional snapshot and attribution; each citation states what it supports. |
| Form availability | A root and form assessment scoped to a named source, independent from lexical review and inflection availability. |
| Translation proposal | Community text, author, target sense revision and proposal revision. It never replaces a sense during projection. |

IDs are explicit and stable. Seed examples include `root:قول`, `lexeme:قول:1`, `sense:قول:1:1` and `inflection:قول:1:imperative-2ms`. Existing bookmarks continue to use the canonical three-letter key. The UI projects one row per sense and uses the sense ID, so two meanings or vowel classes with the same Roman form number remain distinct.

## Irregular roots

The structural profile is derived from the root consonants and can contain several traits. It suggests families of rules; it does not generate surfaces or establish dictionary attestation.

| Case | Model fixture | Data behavior |
| --- | --- | --- |
| Sound | كتب | Stores Form I vowels separately. |
| Hollow | قول | Explicit قَالَ, يَقُولُ and قُلْ override regular-looking output. |
| Assimilated | وعد | Preserves وَعَدَ, يَعِدُ and عِدْ. |
| Defective | رمي | The root ends in ي even when the lemma is رَمَى. |
| Doubled | مدد | Keeps alternative imperative surfaces in one cell. |
| Hamzated | ءكل | Canonical hamza is ء; أكل is an explicit alias. No global alif-to-hamza replacement. |
| Several weak letters | وقي | Carries assimilated, defective and mixed-weak traits together. |

These additional lexical cases live in test fixtures, not the production dictionary. Their review remains pending. The fixtures test data handling; they are not a human-approved morphology benchmark.

## Three different kinds of missing data

**No root entry** means this dictionary does not know the root. It does not claim the combination is impossible.

**Form availability** is `unknown`, `attested`, or `notAttestedInSource`. An evidence assertion requires a scope, lexical citation and completed review. Positive attestation also needs an attested lexeme. A source-specific absence can coexist with evidence from another source; it is never a universal ban on that form.

**Inflection availability** is `available`, `notRecorded`, or `notApplicable`. Available cells need at least one surface. An explicit unavailable cell needs a reason and cannot contain a surface. An absent cell returns `notRecorded`; an unknown lexeme returns a different lookup result. A grammatical gap such as first-person dual can be represented as `notApplicable` without inventing a surface.

Past, present and imperative are not three universal string templates. Each cell records aspect, mood, voice, person, number and gender. The perfect and imperative use `notApplicable` mood; future marking can be added by a later schema change rather than being conflated with the imperfect mood.

## Exceptions and generated forms

`StoredMorphologyProvider` resolves a cell in this order: explicit lexical override, imported cell, generated cell. Rejected records are ignored. A generated record requires a generator version and never creates a dictionary meaning. Several surface variants belong to one cell rather than duplicate records with the same origin.

The [sound Form I provider](MORPHOLOGY.md) now generates active paradigms from explicit vowel classes and a matching vocalized lemma. It preserves lexical/imported exceptions and missing-cell decisions, marks rule output with a version and pending review, and refuses unsupported irregular cases. Passive, energetic and broader irregular generation remain future work. The canonical document is unchanged; runtime generation is separate from dictionary evidence.

## Evidence and review

Root evidence cannot stand in for a lexeme, sense, inflection or example citation. An attested lexeme requires lexical evidence and review. An approved sense requires sense evidence. Completed reviews require reviewer identity and a calendar-valid date. Current draft content remains pending; the importer never invents a reviewer during migration.

Keep earlier source snapshots as separate source records and retain their citations when adding a new revision. Source IDs must be unique. The importer rejects unknown fields so exporting a supported version cannot silently discard unmodeled provenance. It does not maintain an external audit database; durable edit history will be added with the editorial backend.

## Import and projection commands

Run from the repository root:

```sh
bash scripts/lexicon.sh validate ArabicRootTranslator/ArabicRootTranslator/roots.json
bash scripts/lexicon.sh migrate tests/fixtures/legacy-roots-v1.json /tmp/roots-v2.json
bash scripts/lexicon.sh project ArabicRootTranslator/ArabicRootTranslator/roots.json prototype/preview-data.json
bash scripts/check.sh
```

The importer accepts the original flat array as version 1 input or the version 2 object. Unknown versions, fields, duplicate IDs, ambiguous aliases, broken references, invalid vowels or forms, contradictory unavailable cells, unsupported grammar combinations and incomplete provenance assertions are rejected. Writes use an atomic replacement after validation.

SwiftUI reads the canonical document directly. The browser reads `prototype/preview-data.json`, a generated projection of that same document. The check script regenerates it and compares the result to prevent drift. After changing the canonical dictionary, run the projection command before reviewing the browser.

The [Wiktionary pilot adapter](PILOT_IMPORT.md) builds a separate version 2 document at `data/pilot/lexicon.json`, validates it through this same Swift importer and produces `data/pilot/preview-data.json`. It preserves multiple senses per lexeme, canonical hamza, explicit missing cells and per-sense revision citations. Every imported record remains pending. The default browser and native resources are not replaced by the pilot.

## Validation fixtures

`tests/fixtures/legacy-roots-v1.json` preserves the original source array for migration checks. `tests/fixtures/irregular-roots-v2.json` covers the irregular classes, alternative surfaces, multiple Form I vowel classes under حسب, multiple senses, explicit unavailable cells and a separate community proposal.

A source-scoped absence and its reviewer in the latter file are explicitly synthetic test data. They are not claims that كتب Form IX is absent from any real dictionary. The fixture is never bundled in the iOS app or used to generate the default browser preview.


## Sourced flexible metadata and private catalog

Schema 2 now accepts an optional `metadata` envelope with `schemaVersion: 1`, `terms` and `assertions`. Terms use open namespaced IDs and dimensions. Assertions target a root, lexeme, sense or example, retaining independent origin, review, confidence and metadata-specific citations. Arbitrary nested JSON is allowed only inside `details`; unknown structural fields still fail validation. Frequency observations require a named corpus and valid counts. Rejected claims do not appear in UI projections. PDF snapshots can use content-addressed `urn:sha256:` source URLs without exposing them as external web links.

The [content agent](CONTENT_AGENT.md) preserves the original three-root base at `data/seed/lexicon.json`. The bundled resource now includes the first PDF-derived draft batch. `backend/content_schema.sql` stores immutable source and dataset snapshots, lexical parent links, scoped metadata assertions, taxonomy definitions, JSONB details and full-text indexes in private `lexicon_admin` tables. SQLite holds local extraction jobs and review/audit state. The complete document remains available for lossless offline export, including irregular overrides, missing forms and form availability. Optional pgvector records are derived indexes tied to exact content hashes; they never replace those canonical records.
