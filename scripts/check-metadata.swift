import Foundation

@main struct MetadataChecks {
    static var checks = 0
    static func expect(_ value: Bool, _ message: String) { precondition(value, message); checks += 1 }
    static func main() throws {
        let base = try LexiconImporter.decode(Data(contentsOf: URL(fileURLWithPath: "data/seed/lexicon.json")))
        var d = base
        let citation = Citation(sourceID: d.sources[0].id, locator: "Synthetic test only", coverage: .metadata, note: "Fixture, not a real usage claim")
        let details: [String: MetadataValue] = ["future": .object(["regions": .array([.string("fixture"), .null, .bool(true)])]), "count": .number(25), "totalTokens": .number(1000), "corpusID": .string("synthetic-test")]
        d.metadata = LexicalMetadata(schemaVersion: 1, terms: [
            MetadataTerm(id: "future-topic:fixture", dimension: "future-topic", label: "Fixture topic"),
            MetadataTerm(id: "frequency:common", dimension: "frequency", label: "Common")
        ], assertions: [MetadataAssertion(id: "metadata:test", targetKind: .sense, targetID: d.senses[0].id, termID: "future-topic:fixture", origin: .modelProposed, confidence: 0.8, citations: [citation], review: .pending, details: details)])
        try LexiconImporter.validate(d)
        let decoded = try LexiconImporter.decode(LexiconImporter.encode(d))
        expect(decoded == d, "Nested extensible metadata was lost")
        let badges = d.project().flatMap(\.forms).flatMap { $0.metadata ?? [] }
        expect(badges.count == 1 && badges[0].reviewStatus == .needsReview, "Sense-scoped draft badge leaked or disappeared")
        func rejects(_ change: (inout LexiconDocument) -> Void) {
            var bad = d; change(&bad)
            do { try LexiconImporter.validate(bad); preconditionFailure("Invalid metadata accepted") }
            catch is LexiconValidationError { checks += 1 }
            catch { preconditionFailure("Unexpected validation error") }
        }
        rejects { $0.metadata!.assertions[0].targetKind = .root }
        rejects { $0.metadata!.assertions[0].termID = "missing:term" }
        rejects { $0.metadata!.assertions[0].citations = [] }
        rejects { $0.metadata!.assertions[0].citations[0].coverage = .root }
        rejects { $0.metadata!.assertions[0].confidence = 1.1 }
        rejects { $0.metadata!.assertions[0].review.status = .approved }
        rejects { $0.metadata!.terms[0].dimension = "register" }
        rejects { $0.metadata!.assertions[0].termID = "frequency:common"; $0.metadata!.assertions[0].details = [:] }
        rejects { $0.metadata!.assertions[0].termID = "frequency:common"; $0.metadata!.assertions[0].details!["count"] = .number(1001) }
        d.metadata!.assertions[0].termID = "frequency:common"
        try LexiconImporter.validate(d); checks += 1
        d.metadata!.assertions[0].review = Review(status: .rejected, reviewerID: "fixture", reviewedAt: "2026-12-12")
        expect(d.project().flatMap(\.forms).allSatisfy { $0.metadata == nil }, "Rejected claim shown to learner")
        var object = try JSONSerialization.jsonObject(with: LexiconImporter.encode(d)) as! [String: Any]
        var metadata = object["metadata"] as! [String: Any]; metadata["unexpected"] = true; object["metadata"] = metadata
        do { _ = try LexiconImporter.decode(JSONSerialization.data(withJSONObject: object)); preconditionFailure("Unknown metadata envelope field discarded") }
        catch { checks += 1 }
        d.sources[0].url = "urn:sha256:" + String(repeating: "a", count: 64)
        try LexiconImporter.validate(d)
        expect(d.project().allSatisfy { $0.source?.hasPrefix("urn:") != true }, "Private PDF URN exposed as web link")
        print("PASS: \(checks) metadata checks: scope, evidence, extensibility, review, frequency and private PDF references")
    }
}
