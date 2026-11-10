import Foundation

@main
struct MorphologyChecks {
    struct Benchmark: Decodable {
        var cases: [Case]
        struct Case: Decodable {
            var root: String; var lemma: String; var perfect: String; var imperfect: String
            var sourceURL: String; var groups: [String: [String: String]]
        }
    }
    static var checks = 0
    static func expect(_ value: @autoclosure () -> Bool, _ message: String) {
        checks += 1; precondition(value(), message)
    }
    static func load(_ path: String) throws -> LexiconDocument {
        try LexiconImporter.decode(Data(contentsOf: URL(fileURLWithPath: path)))
    }
    static func features(_ group: String, _ pronoun: String) -> InflectionFeatures {
        let p = ConjugationPronoun.all.first { $0.id == pronoun }!
        let aspect: VerbAspect = group == "perfect" ? .perfect : (group == "imperative" ? .imperative : .imperfect)
        return InflectionFeatures(aspect: aspect, mood: aspect == .imperfect ? VerbMood(rawValue: group)! : .notApplicable,
            voice: .active, person: p.person, number: p.number, gender: p.gender)
    }
    static func recorded(_ provider: SoundFormIMorphologyProvider, _ id: String, _ f: InflectionFeatures) -> InflectedForm {
        guard case .recorded(let r) = provider.lookup(lexemeID: id, features: f) else { preconditionFailure("Expected recorded/generated form: \(id) \(f)") }
        return r
    }
    static func unsupported(_ result: InflectionLookup) -> Bool {
        if case .unsupported(let reason) = result { return !reason.isEmpty }; return false
    }
    static func main() throws {
        let seed = try load("ArabicRootTranslator/ArabicRootTranslator/roots.json")
        let irregular = try load("tests/fixtures/irregular-roots-v2.json")
        let benchmark = try JSONDecoder().decode(Benchmark.self, from: Data(contentsOf: URL(fileURLWithPath: "tests/fixtures/sound-form-i-benchmark.json")))
        expect(Set(benchmark.cases.map { $0.perfect + $0.imperfect }).count == 6, "Benchmark must cover all six supported vowel pairs")
        var compared = 0
        for item in benchmark.cases {
            let root = LexicalRoot(id: "root:benchmark", consonants: item.root.map(String.init), aliases: [], transliteration: "benchmark", title: "Test fixture", note: "Pending independent editorial review", citations: [], review: .pending)
            let lexeme = Lexeme(id: "lexeme:benchmark", rootID: root.id, formNumber: 1, lemma: item.lemma, transliteration: "benchmark", vowelClass: VowelClass(perfect: item.perfect, imperfect: item.imperfect), attestation: .unverified, citations: [], review: .pending, note: "Independent table regression fixture")
            var d = LexiconDocument(schemaVersion: 2, datasetVersion: "test-only", sources: [], roots: [root], formAvailability: [], lexemes: [lexeme], senses: [], inflectedForms: [], examples: [], proposals: [])
            let provider = SoundFormIMorphologyProvider(document: d)
            expect(provider.unsupportedReason(lexemeID: lexeme.id) == nil, "Rejected supported vowel class")
            for (group, forms) in item.groups {
                for (pronoun, expected) in forms {
                    let actual = recorded(provider, lexeme.id, features(group, pronoun))
                    expect(actual.variants.map(\.text) == [expected], "\(item.root) \(group) \(pronoun): expected \(expected), got \(actual.variants)")
                    compared += 1
                }
            }
            let sections = ConjugationSection.project(lexemeID: lexeme.id, using: provider)
            expect(sections.map { $0.rows.count } == [14, 14, 14, 14, 6], "Missing pronoun or mood rows")
            for section in sections {
                expect(Set(section.rows.map(\.id)).count == section.rows.count, "Duplicate row identity")
                for row in section.rows {
                    let f = features(section.id, row.id)
                    let record = recorded(provider, lexeme.id, f)
                    expect(record.origin == .generated && record.review == .pending && record.generatorVersion == SoundFormIMorphologyProvider.version && record.citations.isEmpty, "Generation invented review, evidence or lost version")
                    d.inflectedForms.append(record)
                }
            }
            try LexiconImporter.validate(d)
            let roundtrip = try LexiconImporter.decode(LexiconImporter.encode(d))
            expect(roundtrip == d, "Generated records do not survive import/export")
        }
        expect(compared == 136, "Independent expectations were unexpectedly removed")
        let provider = SoundFormIMorphologyProvider(document: seed)
        let id = "lexeme:كتب:1"
        expect(provider.lookup(lexemeID: "missing", features: .pastHe) == .unknownLexeme, "Unknown lexeme became a word")
        expect(recorded(provider, id, .imperativeYou).origin == .lexicalOverride, "Stored imperative lost priority")
        expect(recorded(provider, "lexeme:قول:1", .imperativeYou).variants.first?.text == "قُلْ", "Irregular lexical exception changed")
        expect(unsupported(provider.lookup(lexemeID: "lexeme:قول:1", features: features("jussive", "1s"))), "Hollow root used sound rules")
        expect(unsupported(provider.lookup(lexemeID: "lexeme:كتب:3", features: features("indicative", "1s"))), "Derived form used Form I rules")
        var passive = features("indicative", "1s"); passive.voice = .passive
        expect(unsupported(provider.lookup(lexemeID: id, features: passive)), "Passive voice was guessed")
        var energetic = features("indicative", "1s"); energetic.mood = .energetic
        expect(unsupported(provider.lookup(lexemeID: id, features: energetic)), "Energetic mood was guessed")
        var badMood = features("perfect", "1s"); badMood.mood = .jussive
        expect(unsupported(provider.lookup(lexemeID: id, features: badMood)), "Invalid aspect/mood accepted")
        var badGender = features("perfect", "1s"); badGender.gender = .masculine
        expect(unsupported(provider.lookup(lexemeID: id, features: badGender)), "First-person gender ambiguity silently accepted")
        var dual = features("perfect", "1s"); dual.number = .dual
        let noDual = recorded(provider, id, dual)
        expect(noDual.status == .notApplicable && noDual.variants.isEmpty && noDual.reason != nil, "First-person dual was fabricated")
        let noImperative = recorded(provider, id, features("imperative", "3ms"))
        expect(noImperative.status == .notApplicable, "Third-person direct imperative was fabricated")
        for key in ["وعد", "رمي", "مدد", "ءكل", "وقي"] {
            let p = SoundFormIMorphologyProvider(document: irregular)
            expect(unsupported(p.lookup(lexemeID: "lexeme:\(key):1", features: features("jussive", "1s"))), "Irregular \(key) used sound rules")
            expect(recorded(p, "lexeme:\(key):1", .imperativeYou).origin == .lexicalOverride, "Irregular override lost")
        }
        for vowels in [VowelClass(perfect: "u", imperfect: "a"), VowelClass(perfect: "a", imperfect: "x")] {
            var d = seed; d.lexemes[0].vowelClass = vowels
            expect(unsupported(SoundFormIMorphologyProvider(document: d).lookup(lexemeID: id, features: features("perfect", "1s"))), "Unsupported vowel class was used")
        }
        for lemma in ["كتب", "كَتِبَ", "كَتَبَّ", "كَتَبَ extra"] {
            var d = seed; d.lexemes[0].lemma = lemma
            expect(unsupported(SoundFormIMorphologyProvider(document: d).lookup(lexemeID: id, features: features("perfect", "1s"))), "Inconsistent lemma was conjugated")
        }
        var noVowels = seed; noVowels.lexemes[0].vowelClass = nil
        expect(unsupported(SoundFormIMorphologyProvider(document: noVowels).lookup(lexemeID: id, features: features("perfect", "1s"))), "Vowels were inferred from a lemma")

        let target = features("jussive", "1s")
        let generated = recorded(provider, id, target)
        var d = seed
        var stale = generated; stale.id = "test:stale"; stale.generatorVersion = "old-engine-version"
        stale.variants = [SurfaceVariant(text: "STALE")]; d.inflectedForms.append(stale)
        expect(recorded(SoundFormIMorphologyProvider(document: d), id, target).variants == generated.variants, "Old rule cache was reused")
        d = seed
        var imported = generated; imported.id = "test:imported"; imported.origin = .imported; imported.generatorVersion = nil
        imported.variants = [SurfaceVariant(text: "IMPORTED")]
        var override = imported; override.id = "test:override"; override.origin = .lexicalOverride
        override.variants = [SurfaceVariant(text: "OVERRIDE"), SurfaceVariant(text: "ALTERNATIVE")]
        d.inflectedForms += [generated, imported, override]
        expect(recorded(SoundFormIMorphologyProvider(document: d), id, target).variants.count == 2, "Exception alternatives were merged or dropped")
        d.inflectedForms.removeAll { $0.id == override.id }
        expect(recorded(SoundFormIMorphologyProvider(document: d), id, target).variants.first?.text == "IMPORTED", "Imported record lost to generated output")
        d.inflectedForms.removeAll { $0.id == imported.id }
        d.inflectedForms[d.inflectedForms.count - 1].review = Review(status: .rejected, reviewerID: "test-only", reviewedAt: "2026-10-19")
        expect(unsupported(SoundFormIMorphologyProvider(document: d).lookup(lexemeID: id, features: target)), "Rejected generation was silently recreated")
        var blocked = override; blocked.status = .notRecorded; blocked.variants = []; blocked.reason = "Editorial hold"
        d.inflectedForms.append(blocked)
        expect(recorded(SoundFormIMorphologyProvider(document: d), id, target).reason == "Editorial hold", "Explicit unavailable override was bypassed")
        blocked.status = .notApplicable; blocked.id = "test:grammar-gap"; d.inflectedForms[d.inflectedForms.count - 1] = blocked
        expect(recorded(SoundFormIMorphologyProvider(document: d), id, target).status == .notApplicable, "Lexical grammatical gap was bypassed")
        var rejected = seed; rejected.roots[0].review.status = .rejected
        expect(SoundFormIMorphologyProvider(document: rejected).lookup(lexemeID: id, features: target) == .unknownLexeme, "Rejected root leaked through fallback")
        let pilot = try load("data/pilot/lexicon.json")
        let pilotRecord = recorded(SoundFormIMorphologyProvider(document: pilot), "lexeme:wiktionary:ktb-I", .presentHe)
        expect(pilotRecord.status == .notRecorded && pilotRecord.origin == .imported, "Import's explicit missing cell was overwritten")
        let projected = seed.project().flatMap(\.forms)
        expect(projected.filter { !($0.conjugation ?? []).isEmpty }.count == 2, "Conjugation spread to unsupported lexemes")
        expect(projected.first { $0.lexemeID == "lexeme:قول:1" }?.conjugationNote?.contains("irregular") == true, "Missing irregular explanation")
        expect(projected.count == seed.senses.count && seed.lexemes.count == 7, "Generation invented dictionary entries")
        print("PASS: \(checks) morphology checks, including \(compared) independent expected forms across six vowel classes")
    }
}
