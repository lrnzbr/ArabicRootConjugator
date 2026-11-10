# Reproducible dictionary pilot

The first import pilot is ready for editorial review. It contains **6 roots, 8 verb lexemes and 23 English senses**, with 8 explicit citation lemmas and 16 deliberately unrecorded present/imperative cells. All records remain unverified and need Arabic review. No examples or generated conjugation tables were imported.

Open [the pilot explorer](http://127.0.0.1:8766/prototype/?dataset=pilot) after starting the repository's preview server. The dataset selector switches between the original seed and the imported collection. The native app still uses the original seed; the pilot is a separate review dataset.

## Included content

| Root | Imported verb forms | Structural case |
| --- | --- | --- |
| كتب | I, III, VIII | Sound |
| علم | I | Sound |
| قول | I | Hollow |
| وعد | I | Assimilated |
| رمي | I | Defective |
| ءكل | I, with explicit alias أكل | Hamzated |

Each definition has its own sense ID and source revision. Multiple meanings of Form VIII are separate rows, rather than one combined translation. Root titles and Latin transliteration are local drafts. The language variety is `arabicUnspecified`; an Arabic section alone does not establish Modern Standard Arabic usage. Source usage labels and argument frames are retained in the review report for an editor to resolve.

## Source selection and rights packaging

The pilot uses eleven pinned English Wiktionary pages through the official [MediaWiki revisions API](https://www.mediawiki.org/wiki/API:Revisions). This keeps the sample small and separates Arabic verb sections from homographs, nouns and other languages. A full Kaikki extraction is unnecessary at this size, and its processed Arabic collection combines multiple sources.

The [manifest](../data/pilot/manifest.json) pins page and revision IDs, full revision SHA-1, selected-excerpt SHA-256, section selectors, expected root and lemma, and the local license text hash. Fetching verifies the complete revision before selecting excerpts. Cached excerpts contain only selected headword/root/pronunciation evidence and standalone definition lines. Quotations, nested examples, audio and generated paradigms are excluded.

Wiktionary contributors receive pinned entry links and contributor-history links in [the credits](../data/pilot/credits.html), [NOTICE](../data/pilot/NOTICE.md) and [machine-readable attribution](../data/pilot/attribution.json), including entries deferred from import. The [CC BY-SA 4.0 text](../data/pilot/licenses/CC-BY-SA-4.0.txt) is included locally, with modification notices. The pilot data and local adaptations carry that license; this does not assign a license to application code or the original seed. See [Wikimedia's content terms](https://foundation.wikimedia.org/wiki/Policy:Terms_of_Use#7._Licensing_of_Content).

## Build and verify

From the repository root:

```sh
bash scripts/pilot.sh build
bash scripts/check.sh
```

Building works offline from the committed excerpts. It compiles the Swift validator, stages the new document, validates all schema relationships, and projects the browser data before replacing output files. An unsupported definition is queued for review. Hash failures or schema validation errors fail the build without replacing generated output.

To reproduce the cached excerpts from their pinned upstream revisions, with network access:

```sh
bash scripts/pilot.sh fetch
```

The fetch was executed successfully on 19 October 2026 and reproduced all eleven excerpt hashes. It never falls back to the latest page. `bash scripts/pilot.sh check` performs the offline artifact/hash comparison; the full `scripts/check.sh` also verifies the Swift schema and browser projection. Adding or updating source revisions requires an intentional manifest update and review of the resulting diff.

## Editorial handoff

Use [review.csv](../data/pilot/review.csv) for the 23 imported senses and [review.json](../data/pilot/review.json) for raw definitions, source labels, argument frames, headword specifications and deferred items. The worksheet is an export for review; editing it does not automatically approve or overwrite dictionary data. The eventual editorial import must preserve reviewer identity, date, citations and sense revisions.

Four items need special handling:

| Item | Reason | Next action |
| --- | --- | --- |
| مدد / مد | No single explicit vocalized lemma in the selected evidence | Resolve the source template or verify the lemma independently before import. |
| وقي / وقى | No single explicit vocalized lemma in the selected evidence | Resolve the mixed weak lemma and paradigm explicitly. |
| حسب | No single explicit vocalized lemma in the selected evidence | Separate vowel classes and meanings before adding lexemes. |
| أكل transferred-sense heading | Introduces nested meanings rather than a standalone definition | Review and split nested senses with their labels and usage. |

The adapter is intentionally limited to these pinned entries. It does not execute wiki templates or infer lexical existence from a root pattern. Broad import support, reviewed learning examples, editorial approval and full conjugation remain subsequent work.
