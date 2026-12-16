import Foundation

// UI selection and projections remain separate from the canonical lexical records.
struct RootConjugation: Hashable {
    var letter1: String
    var letter2: String
    var letter3: String
    var key: String { letter1 + letter2 + letter3 }
}

enum ReviewStatus: String, Codable { case needsReview, approved, rejected }
struct Review: Codable, Hashable {
    var status: ReviewStatus
    var reviewerID: String?
    var reviewedAt: String?
    var note: String?
    static let pending = Review(status: .needsReview)
}

enum ReuseStatus: String, Codable {
    case projectOriginal, licensedWithConditions, referenceOnly, permissionRequired, unresolved
}
struct DictionarySource: Codable, Identifiable, Hashable {
    var id: String
    var title: String
    var url: String
    var licenseIdentifier: String?
    var licenseURL: String?
    var reuseStatus: ReuseStatus
    var attribution: String?
    var snapshot: String?
    var note: String
}

enum EvidenceCoverage: String, Codable { case root, lexeme, sense, inflection, example, metadata }
struct Citation: Codable, Hashable {
    var sourceID: String
    var locator: String
    var coverage: EvidenceCoverage
    var accessedAt: String?
    var note: String
}

// Metadata is a set of sourced claims, not a single classification forced on
// every sense. Open dimension names and JSON details permit future use cases.
enum MetadataValue: Codable, Hashable {
    case string(String), number(Double), bool(Bool), array([MetadataValue]), object([String: MetadataValue]), null
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let v = try? c.decode(Bool.self) { self = .bool(v) }
        else if let v = try? c.decode(Double.self) { self = .number(v) }
        else if let v = try? c.decode(String.self) { self = .string(v) }
        else if let v = try? c.decode([MetadataValue].self) { self = .array(v) }
        else { self = .object(try c.decode([String: MetadataValue].self)) }
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let v): try c.encode(v)
        case .number(let v): try c.encode(v)
        case .bool(let v): try c.encode(v)
        case .array(let v): try c.encode(v)
        case .object(let v): try c.encode(v)
        case .null: try c.encodeNil()
        }
    }
}
struct MetadataTerm: Codable, Identifiable, Hashable {
    var id: String
    var dimension: String
    var label: String
    var description: String?
}
enum MetadataTargetKind: String, Codable { case root, lexeme, sense, example }
enum MetadataOrigin: String, Codable { case imported, editorial, modelProposed }
struct MetadataAssertion: Codable, Identifiable, Hashable {
    var id: String
    var targetKind: MetadataTargetKind
    var targetID: String
    var termID: String
    var origin: MetadataOrigin
    var confidence: Double?
    var citations: [Citation]
    var review: Review
    var details: [String: MetadataValue]?
}
struct LexicalMetadata: Codable, Hashable {
    var schemaVersion: Int
    var terms: [MetadataTerm]
    var assertions: [MetadataAssertion]
}

enum RootTrait: String, Codable, CaseIterable {
    case sound, assimilated, hollow, defective, doubled, hamzated, mixedWeak
    var label: String {
        switch self {
        case .sound: return "Sound root"
        case .assimilated: return "Assimilated root"
        case .hollow: return "Hollow root"
        case .defective: return "Defective root"
        case .doubled: return "Doubled root"
        case .hamzated: return "Hamzated root"
        case .mixedWeak: return "Multiple weak letters"
        }
    }
}

struct LexicalRoot: Codable, Identifiable, Hashable {
    var id: String
    var consonants: [String]
    var aliases: [String]
    var transliteration: String
    var title: String
    var note: String
    var citations: [Citation]
    var review: Review
    var key: String { consonants.joined() }
    // Shape identifies possible rule families, never attestation or an inflection.
    var traits: [RootTrait] {
        var result: [RootTrait] = []
        let weak = consonants.enumerated().filter { ["و", "ي"].contains($0.element) }.map(\.offset)
        if weak.contains(0) { result.append(.assimilated) }
        if weak.contains(1) { result.append(.hollow) }
        if weak.contains(2) { result.append(.defective) }
        if consonants.count == 3 && consonants[1] == consonants[2] { result.append(.doubled) }
        if consonants.contains("ء") { result.append(.hamzated) }
        if weak.count > 1 { result.append(.mixedWeak) }
        return result.isEmpty ? [.sound] : result
    }
}

enum AttestationStatus: String, Codable { case unverified, attested }
enum AvailabilityStatus: String, Codable { case unknown, attested, notAttestedInSource }
struct FormAvailability: Codable, Identifiable, Hashable {
    var rootID: String
    var formNumber: Int
    var status: AvailabilityStatus
    var scope: String?
    var citations: [Citation]
    var review: Review
    var note: String
    var id: String { rootID + ":form:\(formNumber)" }
    var label: String {
        switch status {
        case .unknown: return "Not yet reviewed"
        case .attested: return "Attested in source"
        case .notAttestedInSource: return "Not found in cited source"
        }
    }
}

struct VowelClass: Codable, Hashable {
    var perfect: String
    var imperfect: String
}
struct Lexeme: Codable, Identifiable, Hashable {
    var id: String
    var rootID: String
    var formNumber: Int
    var lemma: String
    var transliteration: String
    var vowelClass: VowelClass?
    var attestation: AttestationStatus
    var citations: [Citation]
    var review: Review
    var note: String
}

struct Sense: Codable, Identifiable, Hashable {
    var id: String
    var lexemeID: String
    var revision: Int
    var language: String
    var gloss: String
    var variety: String
    var register: String
    var prepositions: [String]
    var citations: [Citation]
    var review: Review
}
enum ExampleOrigin: String, Codable { case originalLearningExample, sourceQuotation, adaptedExample }
struct LearningExample: Codable, Identifiable, Hashable {
    var id: String
    var senseID: String
    var arabic: String
    var translation: String
    var translationLanguage: String
    var origin: ExampleOrigin
    var citations: [Citation]
    var review: Review
}

// Proposals are a separate collection. Votes will target (proposalID, revision).
struct TranslationProposal: Codable, Identifiable, Hashable {
    var id: String
    var senseID: String
    var baseSenseRevision: Int
    var revision: Int
    var language: String
    var text: String
    var authorID: String
    var citations: [Citation]
    var review: Review
}

enum VerbAspect: String, Codable { case perfect, imperfect, imperative }
enum VerbMood: String, Codable { case notApplicable, indicative, subjunctive, jussive, energetic }
enum VerbVoice: String, Codable { case active, passive }
enum Person: String, Codable { case first, second, third }
enum GrammaticalNumber: String, Codable { case singular, dual, plural }
enum GrammaticalGender: String, Codable { case masculine, feminine, common }
struct InflectionFeatures: Codable, Hashable {
    var aspect: VerbAspect
    var mood: VerbMood
    var voice: VerbVoice
    var person: Person
    var number: GrammaticalNumber
    var gender: GrammaticalGender
    static let pastHe = InflectionFeatures(aspect: .perfect, mood: .notApplicable, voice: .active, person: .third, number: .singular, gender: .masculine)
    static let presentHe = InflectionFeatures(aspect: .imperfect, mood: .indicative, voice: .active, person: .third, number: .singular, gender: .masculine)
    static let imperativeYou = InflectionFeatures(aspect: .imperative, mood: .notApplicable, voice: .active, person: .second, number: .singular, gender: .masculine)
}

enum InflectionStatus: String, Codable { case available, notRecorded, notApplicable }
enum InflectionOrigin: String, Codable {
    case lexicalOverride, imported, generated
    var priority: Int {
        switch self { case .lexicalOverride: return 0; case .imported: return 1; case .generated: return 2 }
    }
}
struct SurfaceVariant: Codable, Hashable {
    var text: String
    var label: String?
}
struct InflectedForm: Codable, Identifiable, Hashable {
    var id: String
    var lexemeID: String
    var features: InflectionFeatures
    var status: InflectionStatus
    var variants: [SurfaceVariant]
    var origin: InflectionOrigin
    var generatorVersion: String?
    var reason: String?
    var citations: [Citation]
    var review: Review
}

enum InflectionLookup: Equatable {
    case recorded(InflectedForm)
    case notRecorded
    case unknownLexeme
    case unsupported(String)
}
protocol MorphologyProvider {
    func lookup(lexemeID: String, features: InflectionFeatures) -> InflectionLookup
}
struct StoredMorphologyProvider: MorphologyProvider {
    var document: LexiconDocument
    func lookup(lexemeID: String, features: InflectionFeatures) -> InflectionLookup {
        guard let lexeme = document.lexemes.first(where: { $0.id == lexemeID && $0.review.status != .rejected }),
              document.roots.contains(where: { $0.id == lexeme.rootID && $0.review.status != .rejected }) else { return .unknownLexeme }
        // Explicit exceptions (including an unavailable cell) win over generated data.
        let matches = document.inflectedForms.filter { $0.lexemeID == lexemeID && $0.features == features && $0.review.status != .rejected }
        guard let record = matches.min(by: { $0.origin.priority < $1.origin.priority }) else { return .notRecorded }
        return .recorded(record)
    }
}

struct LexiconDocument: Codable, Equatable {
    var schemaVersion: Int
    var datasetVersion: String
    var sources: [DictionarySource]
    var roots: [LexicalRoot]
    var formAvailability: [FormAvailability]
    var lexemes: [Lexeme]
    var senses: [Sense]
    var inflectedForms: [InflectedForm]
    var examples: [LearningExample]
    var proposals: [TranslationProposal]
    var metadata: LexicalMetadata? = nil

    func root(for key: String) -> LexicalRoot? {
        // Aliases are explicit. Do not collapse hamza seats or weak letters globally.
        roots.first { ($0.key == key || $0.aliases.contains(key)) && $0.review.status != .rejected }
    }

    func metadataBadges(targetIDs: Set<String>) -> [MetadataBadge]? {
        guard let metadata else { return nil }
        let badges = metadata.assertions.filter { targetIDs.contains($0.targetID) && $0.review.status != .rejected }.compactMap { assertion -> MetadataBadge? in
            guard let term = metadata.terms.first(where: { $0.id == assertion.termID }) else { return nil }
            return MetadataBadge(id: assertion.id, termID: term.id, dimension: term.dimension,
                label: term.label, reviewStatus: assertion.review.status, origin: assertion.origin)
        }.sorted { $0.id < $1.id }
        return badges.isEmpty ? nil : badges
    }

    func project(language: String = "en") -> [RootEntry] {
        let morphology = StoredMorphologyProvider(document: self)
        let conjugator = SoundFormIMorphologyProvider(document: self)
        func surface(_ lexemeID: String, _ features: InflectionFeatures) -> String? {
            guard case .recorded(let record) = morphology.lookup(lexemeID: lexemeID, features: features),
                  record.status == .available else { return nil }
            return record.variants.first?.text
        }
        func reference(for citations: [Citation]) -> String? {
            guard let citation = citations.first else { return nil }
            guard let url = sources.first(where: { $0.id == citation.sourceID })?.url,
                  ["https", "http"].contains(URL(string: url)?.scheme ?? "") else { return nil }
            return url
        }
        var result: [RootEntry] = []
        for root in roots where root.review.status != .rejected {
            var forms: [LexicalForm] = []
            let rootLexemes = lexemes.filter { $0.rootID == root.id && $0.review.status != .rejected }
            for lexeme in rootLexemes {
                let lexemeSenses = senses.filter { $0.lexemeID == lexeme.id && $0.language == language && $0.review.status != .rejected }
                for sense in lexemeSenses {
                    let example: LearningExample? = examples.first(where: { $0.senseID == sense.id && $0.translationLanguage == language && $0.review.status != .rejected })
                    let citations: [Citation] = sense.citations + lexeme.citations + root.citations
                    forms.append(LexicalForm(id: sense.id, lexemeID: lexeme.id, number: lexeme.formNumber,
                        arabic: lexeme.lemma, transliteration: lexeme.transliteration, meaning: sense.gloss,
                        present: surface(lexeme.id, .presentHe), imperative: surface(lexeme.id, .imperativeYou),
                        example: example?.arabic, translation: example?.translation, note: lexeme.note,
                        source: reference(for: citations), reviewStatus: sense.review.status,
                        metadata: metadataBadges(targetIDs: [root.id, lexeme.id, sense.id]),
                        senseRevision: sense.revision, datasetVersion: datasetVersion,
                        conjugation: ConjugationSection.project(lexemeID: lexeme.id, using: conjugator),
                        conjugationNote: conjugator.unsupportedReason(lexemeID: lexeme.id)
                            ?? "Active Standard Arabic patterns from the stored vowel class (\(lexeme.vowelClass!.perfect) → \(lexeme.vowelClass!.imperfect)). Generated forms await Arabic review. Stored forms and explicit missing cells take precedence."))
                }
            }
            forms.sort { $0.number == $1.number ? $0.id < $1.id : $0.number < $1.number }
            let availability = formAvailability.filter { $0.rootID == root.id }.sorted { $0.formNumber < $1.formNumber }
            result.append(RootEntry(id: root.key, rootID: root.id, aliases: root.aliases,
                transliteration: root.transliteration, meaning: root.title,
                kind: root.traits.map(\.label).joined(separator: " · "), note: root.note,
                source: reference(for: root.citations), forms: forms, availability: availability))
        }
        return result
    }
}

struct RootEntry: Codable, Identifiable, Hashable {
    var id: String
    var rootID: String
    var aliases: [String]
    var transliteration: String
    var meaning: String
    var kind: String
    var note: String
    var source: String?
    var forms: [LexicalForm]
    var availability: [FormAvailability]
    var displayRoot: String { id.map(String.init).joined(separator: " · ") }
    func availabilityLabel(for number: Int) -> String {
        availability.first { $0.formNumber == number }?.label ?? "Not yet reviewed"
    }
}
struct MetadataBadge: Codable, Identifiable, Hashable {
    var id: String
    var termID: String
    var dimension: String
    var label: String
    var reviewStatus: ReviewStatus
    var origin: MetadataOrigin
}
struct LexicalForm: Codable, Identifiable, Hashable {
    var id: String
    var lexemeID: String
    var number: Int
    var arabic: String
    var transliteration: String
    var meaning: String
    var present: String?
    var imperative: String?
    var example: String?
    var translation: String?
    var note: String
    var source: String?
    var reviewStatus: ReviewStatus
    var metadata: [MetadataBadge]? = nil
    var senseRevision: Int?
    var datasetVersion: String?
    var conjugation: [ConjugationSection]?
    var conjugationNote: String?
    var roman: String { (1...10).contains(number) ? Self.numerals[number - 1] : "?" }
    static let numerals = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
}

struct LexiconValidationError: Error, CustomStringConvertible {
    var issues: [String]
    var description: String { issues.joined(separator: "\n") }
}

enum LexiconImporter {
    static func decode(_ data: Data) throws -> LexiconDocument {
        let object = try JSONSerialization.jsonObject(with: data)
        try checkShape(object)
        let document: LexiconDocument
        if object is [Any] {
            document = try migrate(JSONDecoder().decode([LegacyRoot].self, from: data))
        } else {
            document = try JSONDecoder().decode(LexiconDocument.self, from: data)
        }
        try validate(document)
        return document
    }

    // Reject unknown fields rather than silently dropping source metadata on export.
    private static func checkShape(_ object: Any) throws {
        var issues: [String] = []
        let records: [String: Set<String>] = [
            "sources": ["id", "title", "url", "licenseIdentifier", "licenseURL", "reuseStatus", "attribution", "snapshot", "note"],
            "roots": ["id", "consonants", "aliases", "transliteration", "title", "note", "citations", "review"],
            "formAvailability": ["rootID", "formNumber", "status", "scope", "citations", "review", "note"],
            "lexemes": ["id", "rootID", "formNumber", "lemma", "transliteration", "vowelClass", "attestation", "citations", "review", "note"],
            "senses": ["id", "lexemeID", "revision", "language", "gloss", "variety", "register", "prepositions", "citations", "review"],
            "inflectedForms": ["id", "lexemeID", "features", "status", "variants", "origin", "generatorVersion", "reason", "citations", "review"],
            "examples": ["id", "senseID", "arabic", "translation", "translationLanguage", "origin", "citations", "review"],
            "proposals": ["id", "senseID", "baseSenseRevision", "revision", "language", "text", "authorID", "citations", "review"]
        ]
        let nested: [String: Set<String>] = [
            "review": ["status", "reviewerID", "reviewedAt", "note"],
            "citations": ["sourceID", "locator", "coverage", "accessedAt", "note"],
            "features": ["aspect", "mood", "voice", "person", "number", "gender"],
            "vowelClass": ["perfect", "imperfect"], "variants": ["text", "label"],
            "metadata": ["schemaVersion", "terms", "assertions"],
            "terms": ["id", "dimension", "label", "description"],
            "assertions": ["id", "targetKind", "targetID", "termID", "origin", "confidence", "citations", "review", "details"]
        ]
        func check(_ value: [String: Any], allowed: Set<String>, path: String) {
            for key in value.keys where !allowed.contains(key) { issues.append("\(path).\(key): unknown field") }
            for (key, fields) in nested {
                if let child = value[key] as? [String: Any] { check(child, allowed: fields, path: path + "." + key) }
                if let children = value[key] as? [[String: Any]] {
                    for (i, child) in children.enumerated() { check(child, allowed: fields, path: "\(path).\(key)[\(i)]") }
                }
            }
        }
        if let legacy = object as? [[String: Any]] {
            for (i, root) in legacy.enumerated() {
                check(root, allowed: ["id", "transliteration", "meaning", "kind", "note", "source", "forms"], path: "legacy[\(i)]")
                for (j, form) in ((root["forms"] as? [[String: Any]]) ?? []).enumerated() {
                    check(form, allowed: ["number", "arabic", "transliteration", "meaning", "present", "imperative", "example", "translation", "note"], path: "legacy[\(i)].forms[\(j)]")
                }
            }
        } else if let top = object as? [String: Any] {
            check(top, allowed: Set(records.keys).union(["schemaVersion", "datasetVersion", "metadata"]), path: "document")
            for (key, fields) in records {
                for (i, record) in ((top[key] as? [[String: Any]]) ?? []).enumerated() {
                    check(record, allowed: fields, path: "\(key)[\(i)]")
                }
            }
        }
        if !issues.isEmpty { throw LexiconValidationError(issues: issues) }
    }

    static func encode(_ document: LexiconDocument) throws -> Data {
        try validate(document)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(document)
    }

    static func validate(_ d: LexiconDocument) throws {
        var issues: [String] = []
        func require(_ condition: Bool, _ message: String) { if !condition { issues.append(message) } }
        func ids<T: Identifiable>(_ items: [T], _ name: String) -> Set<String> where T.ID == String {
            let values = items.map(\.id)
            require(values.allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }, "\(name): empty ID")
            require(Set(values).count == values.count, "\(name): duplicate ID")
            return Set(values)
        }
        func nonempty(_ text: String) -> Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        func webURL(_ value: String) -> Bool {
            guard let url = URL(string: value) else { return false }
            return ["https", "http"].contains(url.scheme) && url.host != nil
        }
        func date(_ value: String) -> Bool {
            let formatter = DateFormatter(); formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(secondsFromGMT: 0); formatter.dateFormat = "yyyy-MM-dd"; formatter.isLenient = false
            return value.count == 10 && formatter.date(from: value).map { formatter.string(from: $0) == value } == true
        }
        func review(_ r: Review, _ context: String) {
            if r.status != .needsReview {
                require(r.reviewerID.map(nonempty) == true && r.reviewedAt.map(date) == true, "\(context): completed review needs reviewer and date")
            }
            if let value = r.reviewedAt { require(date(value), "\(context): invalid review date") }
        }
        let sourceIDs = ids(d.sources, "sources"), rootIDs = ids(d.roots, "roots"), lexemeIDs = ids(d.lexemes, "lexemes")
        let senseIDs = ids(d.senses, "senses")
        _ = ids(d.inflectedForms, "inflectedForms"); _ = ids(d.examples, "examples"); _ = ids(d.proposals, "proposals")
        _ = ids(d.formAvailability, "formAvailability")
        func citations(_ values: [Citation], _ context: String) {
            for c in values {
                require(sourceIDs.contains(c.sourceID), "\(context): unknown source \(c.sourceID)")
                require(nonempty(c.locator) && nonempty(c.note), "\(context): citation needs locator and scope note")
                if let accessedAt = c.accessedAt { require(date(accessedAt), "\(context): invalid citation date") }
            }
        }
        if let metadata = d.metadata {
            require(metadata.schemaVersion == 1, "metadata: unsupported schema version")
            let termIDs = ids(metadata.terms, "metadata terms")
            _ = ids(metadata.assertions, "metadata assertions")
            for term in metadata.terms {
                require(term.id.range(of: "^[a-z][a-z0-9._-]*:[a-z0-9._-]+$", options: .regularExpression) != nil,
                    "metadata term \(term.id): use a namespaced ID")
                require(term.dimension.range(of: "^[a-z][a-z0-9._-]{0,63}$", options: .regularExpression) != nil && term.id.hasPrefix(term.dimension + ":") && nonempty(term.label),
                    "metadata term \(term.id): invalid dimension or label")
            }
            let targets: [MetadataTargetKind: Set<String>] = [.root: rootIDs, .lexeme: lexemeIDs,
                .sense: senseIDs, .example: Set(d.examples.map(\.id))]
            for a in metadata.assertions {
                require(targets[a.targetKind]?.contains(a.targetID) == true && termIDs.contains(a.termID),
                    "metadata assertion \(a.id): unknown target or term")
                require(!a.citations.isEmpty && a.citations.allSatisfy { $0.coverage == .metadata },
                    "metadata assertion \(a.id): needs metadata-specific source evidence")
                if let confidence = a.confidence {
                    require(confidence.isFinite && (0...1).contains(confidence), "metadata assertion \(a.id): invalid confidence")
                }
                if a.termID.hasPrefix("frequency:") {
                    let details = a.details ?? [:]
                    if case .string(let corpus) = details["corpusID"] { require(nonempty(corpus), "metadata \(a.id): empty corpus") }
                    else { require(false, "metadata \(a.id): frequency needs corpusID") }
                    if case .number(let tokens) = details["totalTokens"], case .number(let count) = details["count"] {
                        require(tokens.isFinite && count.isFinite && tokens > 0 && count >= 0 && count <= tokens,
                            "metadata \(a.id): invalid corpus counts")
                    } else { require(false, "metadata \(a.id): frequency needs count and totalTokens") }
                }
                citations(a.citations, a.id); review(a.review, a.id)
            }
        }
        require(d.schemaVersion == 2, "schemaVersion: only version 2 is supported")
        require(nonempty(d.datasetVersion), "datasetVersion: required")
        for source in d.sources {
            require((webURL(source.url) || source.url.range(of: "^urn:sha256:[a-f0-9]{64}$", options: .regularExpression) != nil || (source.reuseStatus == .projectOriginal && source.url.hasPrefix("urn:juthoor:"))) && nonempty(source.title), "source \(source.id): invalid URL or title")
            if source.reuseStatus == .licensedWithConditions {
                require(source.licenseIdentifier.map(nonempty) == true && source.licenseURL.map(webURL) == true && source.attribution.map(nonempty) == true,
                        "source \(source.id): licensed content needs license and attribution")
            }
        }
        var rootKeys = Set<String>(), lookupKeys = Set<String>()
        for root in d.roots {
            require(root.consonants.count == 3 && root.consonants.allSatisfy { RootLexicon.radicals.contains($0) }, "root \(root.id): expected three canonical consonants (bare hamza, no alif)")
            require(rootKeys.insert(root.key).inserted, "root \(root.id): duplicate consonant key")
            for key in [root.key] + root.aliases {
                require(nonempty(key) && lookupKeys.insert(key).inserted, "root \(root.id): empty or ambiguous lookup alias")
            }
            require(nonempty(root.title), "root \(root.id): title required")
            citations(root.citations, root.id); review(root.review, root.id)
        }
        for a in d.formAvailability {
            require(rootIDs.contains(a.rootID) && (1...10).contains(a.formNumber), "availability \(a.id): unknown root or invalid form")
            if a.status != .unknown {
                require(!a.citations.isEmpty && a.scope.map(nonempty) == true && a.review.status == .approved,
                        "availability \(a.id): evidence assertion needs scope, citation and approved review")
                require(a.citations.contains { $0.coverage == .lexeme }, "availability \(a.id): root evidence cannot establish form availability")
            }
            if a.status == .attested {
                require(d.lexemes.contains { $0.rootID == a.rootID && $0.formNumber == a.formNumber && $0.attestation == .attested }, "availability \(a.id): attested status needs an attested lexeme")
            }
            citations(a.citations, a.id); review(a.review, a.id)
        }
        for lexeme in d.lexemes {
            require(rootIDs.contains(lexeme.rootID) && (1...10).contains(lexeme.formNumber), "lexeme \(lexeme.id): unknown root or invalid form")
            require(nonempty(lexeme.lemma) && nonempty(lexeme.transliteration), "lexeme \(lexeme.id): lemma and transliteration required")
            if lexeme.attestation == .attested {
                require(lexeme.citations.contains { $0.coverage == .lexeme } && lexeme.review.status == .approved, "lexeme \(lexeme.id): attestation needs lexical evidence and approved review")
            }
            if let vowels = lexeme.vowelClass {
                require(lexeme.formNumber == 1 && ["a", "i", "u"].contains(vowels.perfect) && ["a", "i", "u"].contains(vowels.imperfect), "lexeme \(lexeme.id): invalid Form I vowel class")
            }
            citations(lexeme.citations, lexeme.id); review(lexeme.review, lexeme.id)
        }
        for sense in d.senses {
            require(lexemeIDs.contains(sense.lexemeID), "sense \(sense.id): unknown lexeme")
            require(sense.revision > 0 && nonempty(sense.gloss) && nonempty(sense.language) && nonempty(sense.variety) && nonempty(sense.register), "sense \(sense.id): missing sense metadata")
            if sense.review.status == .approved {
                require(sense.citations.contains { $0.coverage == .sense }, "sense \(sense.id): approved sense needs sense-level evidence")
            }
            citations(sense.citations, sense.id); review(sense.review, sense.id)
        }
        var slotOrigins = Set<String>()
        for f in d.inflectedForms {
            require(lexemeIDs.contains(f.lexemeID), "inflection \(f.id): unknown lexeme")
            // Compare feature values, never JSON object key order.
            let slot = "\(f.lexemeID)|\(f.features.aspect)|\(f.features.mood)|\(f.features.voice)|\(f.features.person)|\(f.features.number)|\(f.features.gender)|\(f.origin)"
            require(slotOrigins.insert(slot).inserted, "inflection \(f.id): duplicate slot and origin; use variants")
            if f.status == .available {
                require(!f.variants.isEmpty && f.variants.allSatisfy { nonempty($0.text) }, "inflection \(f.id): available cell needs a surface")
            } else {
                require(f.variants.isEmpty && f.reason.map(nonempty) == true, "inflection \(f.id): unavailable cell needs a reason and no surfaces")
            }
            if f.origin == .generated { require(f.generatorVersion.map(nonempty) == true, "inflection \(f.id): generated data needs generator version") }
            let features = f.features
            require(features.aspect == .imperfect ? features.mood != .notApplicable : features.mood == .notApplicable, "inflection \(f.id): incompatible aspect and mood")
            if f.status != .notApplicable && features.aspect == .imperative {
                require(features.person == .second && features.voice == .active, "inflection \(f.id): imperative must be active second person")
            }
            require(f.status == .notApplicable || !(features.person == .first && features.number == .dual), "inflection \(f.id): no first-person dual")
            require(f.status == .notApplicable || (features.person == .first ? features.gender == .common : features.gender != .common), "inflection \(f.id): incompatible person and gender")
            require(Set(f.variants.map(\.text)).count == f.variants.count, "inflection \(f.id): duplicate surface variant")
            if f.review.status == .approved && f.status == .available && f.origin != .generated {
                require(f.citations.contains { $0.coverage == .inflection }, "inflection \(f.id): reviewed surface needs inflection-level evidence")
            }
            citations(f.citations, f.id); review(f.review, f.id)
        }
        for example in d.examples {
            require(senseIDs.contains(example.senseID) && nonempty(example.arabic) && nonempty(example.translation) && nonempty(example.translationLanguage), "example \(example.id): unknown sense or missing content")
            if example.origin != .originalLearningExample {
                require(example.citations.contains { $0.coverage == .example }, "example \(example.id): sourced example needs example-level evidence")
            }
            citations(example.citations, example.id); review(example.review, example.id)
        }
        for proposal in d.proposals {
            require(senseIDs.contains(proposal.senseID) && proposal.revision > 0 && proposal.baseSenseRevision > 0 && nonempty(proposal.text) && nonempty(proposal.authorID) && nonempty(proposal.language), "proposal \(proposal.id): invalid proposal")
            if let sense = d.senses.first(where: { $0.id == proposal.senseID }) {
                require(proposal.baseSenseRevision <= sense.revision, "proposal \(proposal.id): refers to a future sense revision")
            }
            citations(proposal.citations, proposal.id); review(proposal.review, proposal.id)
        }
        if !issues.isEmpty { throw LexiconValidationError(issues: issues) }
    }

    // Original v1 records have no review or per-sense source information. Never
    // promote them to reviewed/attested or claim the root citation proves a sense.
    struct LegacyRoot: Codable {
        var id: String; var transliteration: String; var meaning: String
        var kind: String; var note: String; var source: String; var forms: [LegacyForm]
    }
    struct LegacyForm: Codable {
        var number: Int; var arabic: String; var transliteration: String; var meaning: String
        var present: String; var imperative: String; var example: String; var translation: String; var note: String
    }
    static func migrate(_ legacy: [LegacyRoot]) throws -> LexiconDocument {
        var d = LexiconDocument(schemaVersion: 2, datasetVersion: "seed-2.0.0", sources: [], roots: [], formAvailability: [], lexemes: [], senses: [], inflectedForms: [], examples: [], proposals: [])
        let original = DictionarySource(id: "source:original-seed", title: "Awzaan original seed content", url: "urn:juthoor:original-seed", reuseStatus: .projectOriginal, note: "Original project draft; no redistribution license assigned. Arabic editorial review pending.")
        d.sources.append(original)
        for old in legacy {
            let rootID = "root:" + old.id, sourceID = "source:root-reference:" + old.id
            d.sources.append(DictionarySource(id: sourceID, title: "Quranic Arabic Corpus root reference: " + old.id, url: old.source, reuseStatus: .referenceOnly, note: "Link only. Evidence of root usage; not a license to redistribute the dataset or evidence for every modern sense."))
            let citation = Citation(sourceID: sourceID, locator: old.source, coverage: .root, note: "Migrated root reference; the legacy file did not record an access date. Per-lexeme and per-sense verification is pending.")
            d.roots.append(LexicalRoot(id: rootID, consonants: old.id.map(String.init), aliases: [], transliteration: old.transliteration, title: old.meaning, note: old.note, citations: [citation], review: .pending))
            for number in 1...10 {
                d.formAvailability.append(FormAvailability(rootID: rootID, formNumber: number, status: .unknown, citations: [], review: .pending, note: "Not yet assessed against a named dictionary. Seed entries are unreviewed."))
            }
            for f in old.forms {
                let lexemeID = "lexeme:\(old.id):\(f.number)", senseID = "sense:\(old.id):\(f.number):1"
                d.lexemes.append(Lexeme(id: lexemeID, rootID: rootID, formNumber: f.number, lemma: f.arabic, transliteration: f.transliteration, attestation: .unverified, citations: [citation], review: .pending, note: f.note))
                d.senses.append(Sense(id: senseID, lexemeID: lexemeID, revision: 1, language: "en", gloss: f.meaning, variety: "msa", register: "unspecified", prepositions: [], citations: [], review: .pending))
                for (suffix, features, text) in [("past-3ms", InflectionFeatures.pastHe, f.arabic), ("present-3ms", .presentHe, f.present), ("imperative-2ms", .imperativeYou, f.imperative)] {
                    let available = !text.isEmpty
                    d.inflectedForms.append(InflectedForm(id: "inflection:\(old.id):\(f.number):\(suffix)", lexemeID: lexemeID, features: features, status: available ? .available : .notRecorded, variants: available ? [SurfaceVariant(text: text)] : [], origin: .lexicalOverride, reason: available ? nil : "No value in the original seed", citations: [], review: .pending))
                }
                if !f.example.isEmpty && !f.translation.isEmpty {
                    d.examples.append(LearningExample(id: "example:\(old.id):\(f.number):1", senseID: senseID, arabic: f.example, translation: f.translation, translationLanguage: "en", origin: .originalLearningExample, citations: [], review: .pending))
                }
            }
        }
        try validate(d)
        return d
    }
}

enum RootLexicon {
    // Alif is selectable as a learner input, but is not a canonical root radical.
    static let letters = Array("ءابتثجحخدذرزسشصضطظعغفقكلمنهوي").map(String.init)
    static let radicals = letters.filter { $0 != "ا" }
    static func decode(_ data: Data) throws -> [RootEntry] { try LexiconImporter.decode(data).project() }
    static let document: LexiconDocument? = {
        guard let url = Bundle.main.url(forResource: "roots", withExtension: "json"), let data = try? Data(contentsOf: url) else { return nil }
        return try? LexiconImporter.decode(data)
    }()
    static let entries = document?.project() ?? []
    static func lookup(_ key: String, in entries: [RootEntry] = RootLexicon.entries) -> RootEntry? {
        entries.first { $0.id == key || $0.aliases.contains(key) }
    }
}
