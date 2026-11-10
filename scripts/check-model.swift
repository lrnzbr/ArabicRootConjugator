import Foundation

@main
struct ModelChecks {
    static var checks = 0
    static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
        checks += 1
        precondition(condition(), message)
    }
    static func rejects(_ name: String, _ document: LexiconDocument, _ change: (inout LexiconDocument) -> Void) {
        var invalid = document; change(&invalid)
        do { try LexiconImporter.validate(invalid); preconditionFailure("Accepted invalid data: \(name)") }
        catch is LexiconValidationError { checks += 1 }
        catch { preconditionFailure("Unexpected error for \(name): \(error)") }
    }
    static func main() throws {
        let file = "ArabicRootTranslator/ArabicRootTranslator/roots.json"
        let d = try LexiconImporter.decode(Data(contentsOf: URL(fileURLWithPath: file)))
        let fixtures = try LexiconImporter.decode(Data(contentsOf: URL(fileURLWithPath: "tests/fixtures/irregular-roots-v2.json")))
        for document in [d, fixtures] {
            let roundtrip = try LexiconImporter.decode(LexiconImporter.encode(document))
            expect(document == roundtrip, "Round trip lost IDs, variants, sources, examples or proposals")
        }
        expect(d.schemaVersion == 2 && d.roots.count == 3 && d.lexemes.count == 7 && d.senses.count == 7, "Seed migration changed entry counts")
        expect(d.inflectedForms.count == 21 && d.examples.count == 7 && d.formAvailability.count == 30, "Seed migration lost content")
        expect(d.lexemes.allSatisfy { $0.attestation == .unverified && $0.review.status == .needsReview }, "Migration must not invent attestation or review")
        expect(d.formAvailability.allSatisfy { $0.status == .unknown }, "A seed entry must not establish attestation")
        expect(d.senses.filter { !$0.citations.isEmpty }.count == 2, "Modern-sense references were lost")
        for letter in ["ء", "ط", "ظ", "ه", "و", "ي"] { expect(RootLexicon.letters.contains(letter), "Missing selectable consonant") }
        expect(!RootLexicon.radicals.contains("ا"), "Alif is not a canonical consonant identity")
        let expected: [String: Set<RootTrait>] = ["كتب": [.sound], "قول": [.hollow], "وعد": [.assimilated], "رمي": [.defective], "مدد": [.doubled], "ءكل": [.hamzated], "وقي": [.assimilated, .defective, .mixedWeak]]
        for (key, traits) in expected { expect(Set(fixtures.root(for: key)!.traits) == traits, "Incorrect structural profile for \(key)") }
        expect(fixtures.root(for: "أكل")?.key == "ءكل", "Explicit alias must resolve to canonical hamza")
        expect(fixtures.root(for: "اكل") == nil, "Lookup must not globally merge alif and hamza")
        expect(d.root(for: "لتب") == nil, "Unknown roots must remain unknown")
        let morphology = StoredMorphologyProvider(document: d)
        if case .recorded(let form) = morphology.lookup(lexemeID: "lexeme:قول:1", features: .imperativeYou) {
            expect(form.variants.first?.text == "قُلْ", "Hollow override was lost")
        } else { preconditionFailure("Hollow override is missing") }
        var absent = InflectionFeatures.presentHe; absent.mood = .jussive
        expect(morphology.lookup(lexemeID: "lexeme:قول:1", features: absent) == .notRecorded, "Missing cell must not produce a guess")
        expect(morphology.lookup(lexemeID: "missing", features: .pastHe) == .unknownLexeme, "Unknown lexeme must be distinguishable from an unrecorded cell")
        let complex = StoredMorphologyProvider(document: fixtures)
        for (key, imperative) in [("وعد", "عِدْ"), ("رمي", "اِرْمِ"), ("ءكل", "كُلْ"), ("وقي", "قِ")] {
            guard case .recorded(let form) = complex.lookup(lexemeID: "lexeme:\(key):1", features: .imperativeYou) else { preconditionFailure("Missing irregular fixture") }
            expect(form.variants.first?.text == imperative, "Irregular surface lost")
        }
        guard case .recorded(let doubled) = complex.lookup(lexemeID: "lexeme:مدد:1", features: .imperativeYou) else { preconditionFailure("Missing doubled fixture") }
        expect(doubled.variants.map(\.text) == ["مُدَّ", "اُمْدُدْ"], "Alternative surfaces must survive")
        if case .recorded(let record) = complex.lookup(lexemeID: "lexeme:حسب:1:think", features: .presentHe) {
            expect(record.status == .notRecorded && record.variants.isEmpty && record.reason != nil, "Explicit missing state must preserve its reason")
        } else { preconditionFailure("Explicit missing state was discarded") }
        var impossible = InflectionFeatures.pastHe; impossible.person = .first; impossible.number = .dual; impossible.gender = .common
        if case .recorded(let record) = complex.lookup(lexemeID: "lexeme:حسب:1:think", features: impossible) {
            expect(record.status == .notApplicable && record.reason != nil, "Grammatical absence needs an explicit reason")
        } else { preconditionFailure("Grammatical absence was discarded") }
        var competing = d
        var generated = d.inflectedForms.first { $0.lexemeID == "lexeme:قول:1" && $0.features == .imperativeYou }!
        generated.id = "inflection:synthetic-generated"; generated.origin = .generated; generated.generatorVersion = "test-only-1"
        generated.variants = [SurfaceVariant(text: "DO-NOT-USE")]
        competing.inflectedForms.insert(generated, at: 0)
        try LexiconImporter.validate(competing)
        if case .recorded(let resolved) = StoredMorphologyProvider(document: competing).lookup(lexemeID: "lexeme:قول:1", features: .imperativeYou) {
            expect(resolved.variants[0].text == "قُلْ", "Explicit exception must beat earlier generated data")
        }
        let projected = fixtures.project().first { $0.id == "حسب" }!
        expect(projected.forms.count == 3 && Set(projected.forms.map(\.id)).count == 3, "Same-number lexemes and senses must have distinct UI identity")
        expect(fixtures.lexemes.filter { $0.rootID == "root:حسب" }.compactMap(\.vowelClass).count == 2, "Multiple Form I vowel classes were merged")
        expect(projected.forms.first { $0.lexemeID == "lexeme:حسب:1:think" }?.present == nil, "Projection invented a missing surface")
        expect(projected.forms.first { $0.lexemeID == "lexeme:حسب:1:think" }?.example == nil, "Projection invented a missing example")
        expect(!projected.forms.contains { $0.meaning == fixtures.proposals[0].text }, "Community proposal must not overwrite editorial content")
        expect(fixtures.root(for: "كتب") != nil && fixtures.project().first { $0.id == "كتب" }!.availabilityLabel(for: 9) == "Not found in cited source", "Source-scoped absence lost")
        let legacyData = try Data(contentsOf: URL(fileURLWithPath: "tests/fixtures/legacy-roots-v1.json"))
        let migrated = try LexiconImporter.decode(legacyData)
        expect(migrated == (try? LexiconImporter.decode(legacyData)), "Migration must produce stable IDs")
        let legacy = try JSONDecoder().decode([LexiconImporter.LegacyRoot].self, from: legacyData)
        for old in legacy {
            let root = migrated.project().first { $0.id == old.id }!
            expect(root.meaning == old.meaning && root.note == old.note && root.source == old.source, "Migration lost root content or provenance")
            for oldForm in old.forms {
                let form = root.forms.first { $0.number == oldForm.number }!
                expect(form.arabic == oldForm.arabic && form.meaning == oldForm.meaning && form.present == oldForm.present && form.imperative == oldForm.imperative && form.example == oldForm.example && form.translation == oldForm.translation && form.note == oldForm.note, "Migration lost a legacy field")
            }
        }
        rejects("unknown version", d) { $0.schemaVersion = 3 }
        rejects("duplicate ID", d) { $0.lexemes.append($0.lexemes[0]) }
        rejects("invalid root", d) { $0.roots[0].consonants = ["ك", "ت"] }
        rejects("alif radical", d) { $0.roots[0].consonants = ["ا", "ت", "ب"] }
        rejects("ambiguous alias", d) { $0.roots[0].aliases = ["علم"] }
        rejects("unknown source", d) { $0.roots[0].citations[0].sourceID = "missing" }
        rejects("missing source license", d) { $0.sources[0].reuseStatus = .licensedWithConditions }
        rejects("bad form number", d) { $0.lexemes[0].formNumber = 11 }
        rejects("unknown root", d) { $0.lexemes[0].rootID = "missing" }
        rejects("unknown lexeme", d) { $0.senses[0].lexemeID = "missing" }
        rejects("unknown sense", d) { $0.examples[0].senseID = "missing" }
        rejects("false review", d) { $0.senses[0].review.status = .approved }
        rejects("false attestation", d) { $0.lexemes[0].attestation = .attested }
        rejects("root-only lexical evidence", d) { $0.lexemes[0].attestation = .attested; $0.lexemes[0].review = Review(status: .approved, reviewerID: "test", reviewedAt: "2026-10-19") }
        rejects("unscoped negative evidence", d) { $0.formAvailability[0].status = .notAttestedInSource }
        rejects("blank surface", d) { $0.inflectedForms[0].variants = [] }
        rejects("unknown inflection owner", d) { $0.inflectedForms[0].lexemeID = "missing" }
        rejects("reasonless unavailable", d) { $0.inflectedForms[0].status = .notRecorded; $0.inflectedForms[0].variants = [] }
        rejects("unavailable with surface", d) { $0.inflectedForms[0].status = .notApplicable; $0.inflectedForms[0].reason = "test" }
        rejects("duplicate grammar slot", d) { var f = $0.inflectedForms[0]; f.id = "different-id"; $0.inflectedForms.append(f) }
        rejects("unversioned generated data", d) { $0.inflectedForms[0].origin = .generated }
        rejects("invalid mood", d) { $0.inflectedForms[0].features.mood = .jussive }
        rejects("first-person imperative", d) { $0.inflectedForms[2].features.person = .first }
        rejects("first-person dual surface", fixtures) { let i = $0.inflectedForms.count - 1; $0.inflectedForms[i].status = .available; $0.inflectedForms[i].variants = [SurfaceVariant(text: "INVALID")] }
        rejects("future proposal revision", fixtures) { $0.proposals[0].baseSenseRevision = 99 }
        rejects("invalid calendar date", d) { $0.roots[0].citations[0].accessedAt = "2026-02-31" }
        rejects("unsourced quoted example", d) { $0.examples[0].origin = .sourceQuotation }
        var rejectedRoot = d
        rejectedRoot.roots[0].review = Review(status: .rejected, reviewerID: "test-fixture-reviewer", reviewedAt: "2026-10-19")
        try LexiconImporter.validate(rejectedRoot)
        expect(rejectedRoot.project().count == 2 && rejectedRoot.root(for: "كتب") == nil, "Rejected root leaked into the learner dictionary")
        expect(StoredMorphologyProvider(document: rejectedRoot).lookup(lexemeID: "lexeme:كتب:1", features: .pastHe) == .unknownLexeme, "Rejected root leaked into morphology lookup")
        var multilingual = d
        var french = d.senses[0]; french.id = "sense:fixture:french"; french.language = "fr"; french.gloss = "fixture french meaning"
        multilingual.senses.append(french)
        try LexiconImporter.validate(multilingual)
        expect(!multilingual.project().flatMap(\.forms).contains { $0.id == french.id }, "Projection must not mix gloss languages")
        expect(multilingual.project(language: "fr").flatMap(\.forms).map(\.id) == [french.id], "Language projection lost the requested sense")
        var object = try JSONSerialization.jsonObject(with: LexiconImporter.encode(d)) as! [String: Any]
        object["unknownMetadata"] = "must not be silently lost"
        do { _ = try LexiconImporter.decode(JSONSerialization.data(withJSONObject: object)); preconditionFailure("Unknown fields were silently dropped") }
        catch is LexiconValidationError { checks += 1 }
        do { _ = try LexiconImporter.decode(Data("invalid json".utf8)); preconditionFailure("Invalid JSON was accepted") }
        catch { checks += 1 }
        print("PASS: \(checks) model, migration, provenance, irregular-root, missing-form and rejection checks")
    }
}
