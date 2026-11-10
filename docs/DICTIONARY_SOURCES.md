# Arabic Dictionary Source Research

Research checked on 19 October 2026. Keep the original seed as a development fixture. A separate [Wiktionary pilot](PILOT_IMPORT.md) now imports 23 draft senses from pinned revisions through the MediaWiki API, with attribution and license packaging. The browser has a pilot dataset selector; the native bundle still uses the original seed. Keep morphology providers replaceable.

## Source comparison

| Source | Useful content | Published terms and practical limits | Proposed use |
| --- | --- | --- | --- |
| [English Wiktionary Arabic entries](https://en.wiktionary.org/wiki/Wiktionary:Main_Page) through [Kaikki](https://kaikki.org/dictionary/Arabic/index.html) | English senses, root relations, verb classes, conjugation tables and multiple etymologies | Wikimedia's [content terms](https://foundation.wikimedia.org/wiki/Policy:Terms_of_Use#7._Licensing_of_Content) describe CC BY-SA 4.0 and attribution, modification notices and license notices. Entry history and imported material can add requirements. Kaikki's processed collection merges other sources; prefer its [raw extraction](https://kaikki.org/dictionary/rawdata.html). | Best candidate for a small reviewed definition pilot. Retain entry revision links and attribution. Confirm each record's origin rather than applying one license label to a mixed dataset. |
| [CAMeL Tools morphology databases](https://camel-tools.readthedocs.io/en/latest/api/morphology/database.html) | Lemma analysis, generation and reinflection for MSA and some dialects | The documentation lists CALIMA MSA R13 and Egyptian R13 as GPL v2, Gulf 01 as CC BY 4.0, and MSA S31 as requiring a licensed SAMA 3.1 copy. Database terms differ from tool-code terms. | Evaluate behind the morphology interface after selecting the specific database and distribution approach. It is not a substitute for learner definitions and examples. |
| [Qutrub](https://github.com/linuxscout/qutrub) | Arabic verb conjugation from a vocalized verb and additional lexical inputs | Its [COPYING file](https://raw.githubusercontent.com/linuxscout/qutrub/master/COPYING) contains GPL v2. The README describes input vowels and transitivity. Generating a paradigm does not establish the existence or meaning of a lexeme. | Candidate for an independent morphology comparison or an explicitly chosen dependency. No code or generated tables copied into the app. |
| [Quranic Arabic Corpus](https://corpus.quran.com/download/) | Root usage and annotated Quranic morphology | Its download page supplies GPL language alongside a prohibition on changing the downloaded file. Its [FAQ](https://corpus.quran.com/faq.jsp) also describes noncommercial research use. Those published statements need clarification for a transformed, redistributable product dataset. | Keep reference links. Do not use this as a blanket license for a modified commercial dictionary. Classical examples need explicit variety labels. |
| [Hans Wehr and Cowan fourth edition](https://www.harrassowitz-verlag.de/titel_2675.ahtml) | The root organization and contemporary written Arabic coverage that motivated this app | The publisher lists a commercial print edition, not an open dictionary-data license. An online scan does not establish reuse permission. | Reference for editorial work with an appropriate copy. A content import would need a specific permission agreement. No scan or dictionary text imported. |

The recommendation above is a product and engineering choice. It does not assign a license to the user's code or original seed content. Source records distinguish reference links, content with published license conditions, permission requirements and unresolved rights.

## References for the modern seed senses

Two previously missing references are now recorded per sense and per lexeme:

| Seed entry | Evidence | Remaining work |
| --- | --- | --- |
| كَاتَبَ, Form III, correspondence | [Wiktionary revision 92999325](https://en.wiktionary.org/w/index.php?title=كاتب&oldid=92999325), Arabic verb sense and conjugation | Arabic editor verifies sense selection, register, argument structure and the original example. |
| اِكْتَتَبَ, Form VIII, subscription and registration | [Wiktionary revision 93321679](https://en.wiktionary.org/w/index.php?title=اكتتب&oldid=93321679), Arabic verb senses and conjugation | Review the magazine-subscription example and its preposition. Split the combined seed gloss into separate senses if needed. |

A citation is evidence to assess, not a completed editorial review. Both records remain unverified and need review. The original example sentences are not quotations from these pages.

## Pilot import requirements

1. Take a small, pinned Wiktionary sample rather than the entire processed multilingual collection. The implemented pilot uses the [MediaWiki revisions API](https://www.mediawiki.org/wiki/API:Revisions) and retains hashes of the full revisions and selected excerpts. Consider Kaikki's raw extraction when scaling beyond the pilot.
2. Select Arabic verb lemmas explicitly. A written word can also be a noun, an inflection or a different language's entry. For example, كاتب has both a verb and a writer noun; matching the unvocalized string alone is insufficient.
3. Preserve root relations, entry revisions, distinct etymologies, Form I vowel classes, sense labels and source-specific identifiers. If no root relationship is available, queue the entry for review rather than infer the root from three visible letters.
4. Keep source text and its attribution together, retain modifications, and ship a readable attribution and license notice with any adopted dataset. Review third-party quotations and audio separately.
5. Validate the resulting version 2 document before replacing a bundled resource. Unknown fields or references must fail the import visibly; do not silently discard them.
6. Have an Arabic editor approve the first collection before labeling it reviewed. Store reviewer identity, date and the evidence scope with that approval.

## Decisions that can wait

The small pilot and its license packaging are complete. Arabic editorial approval, template handling for deferred entries and expansion toward about 100 roots are the next content tasks. They do not require a hosting choice, an account system, a paid dictionary purchase or contacting publishers. Any specific proprietary content permission remains external work; no messages have been sent.
