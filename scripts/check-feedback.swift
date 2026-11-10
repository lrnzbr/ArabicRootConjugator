import Foundation

@main
struct FeedbackChecks {
    static var checks = 0
    static func expect(_ value: @autoclosure () -> Bool, _ message: String) {
        checks += 1; precondition(value(), message)
    }
    static func reply(_ url: URL, _ object: Any, _ status: Int = 200) throws -> (Data, HTTPURLResponse) {
        (try JSONSerialization.data(withJSONObject: object, options: [.fragmentsAllowed]), HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }
    static func main() async throws {
        let fixture = try JSONDecoder().decode(FeedbackReport.self, from: Data(contentsOf: URL(fileURLWithPath: "tests/fixtures/feedback-report.json")))
        try fixture.validate()
        let config = FeedbackConfiguration(schemaVersion: 1, projectURL: "https://abcdefghijklmnopqrst.supabase.co", publishableKey: "sb_publishable_test_fixture_only")
        expect(config.isConfigured, "Publishable config rejected")
        for value in ["sb_secret_TEST", "legacy-jwt", ""] {
            var invalid = config; invalid.publishableKey = value
            expect(!invalid.isConfigured, "Elevated/legacy key accepted")
        }
        for value in ["http://abcdefghijklmnopqrst.supabase.co", "https://evil.test", "https://user@abcdefghijklmnopqrst.supabase.co"] {
            var invalid = config; invalid.projectURL = value
            expect(!invalid.isConfigured, "Unsafe project URL accepted")
        }
        for mutate: (inout FeedbackReport) -> Void in [
            { $0.comment = " " }, { $0.comment = String(repeating: "x", count: 8001) }, { $0.context.cellID = nil },
            { $0.context.senseRevision = 0 }, { $0.delivery = "approved" }, { $0.id = "not-a-uuid" }
        ] {
            var invalid = fixture; mutate(&invalid)
            do { try invalid.validate(); preconditionFailure("Invalid report accepted") }
            catch is FeedbackError { checks += 1 }
        }
        var millis = fixture; millis.createdAt = "2026-10-19T18:00:00.123Z"; try millis.validate()
        let body = try JSONSerialization.jsonObject(with: fixture.rpcBody()) as! [String: Any]
        expect(body["p_id"] as? String == fixture.id && body["reporter_id"] == nil && body["review_status"] == nil, "Client supplied privileged fields")
        expect((body["p_context"] as? [String: Any])?["cellID"] as? String == fixture.context.cellID, "Grammar cell identity lost")
        var calls: [URLRequest] = []
        var saved: Data?
        var rpcs = 0
        let service = FeedbackService(configuration: config, transport: { request in
            calls.append(request)
            if request.url!.path.hasSuffix("signup") {
                return try reply(request.url!, ["access_token": "old-user-jwt", "refresh_token": "refresh", "expires_in": 3600])
            }
            if request.url!.path.hasSuffix("token") {
                return try reply(request.url!, ["access_token": "new-user-jwt", "refresh_token": "rotated", "expires_in": 3600])
            }
            rpcs += 1
            return try reply(request.url!, rpcs == 1 ? [:] : fixture.id as Any, rpcs == 1 ? 401 : 200)
        }, saveSession: { saved = $0 })
        try await service.send(fixture)
        expect(calls.count == 4 && saved != nil, "Auth refresh flow incorrect")
        expect(calls[0].value(forHTTPHeaderField: "Authorization") == nil, "Publishable key used as bearer")
        expect(calls[1].value(forHTTPHeaderField: "Authorization") == "Bearer old-user-jwt", "Missing user JWT")
        expect(calls[3].value(forHTTPHeaderField: "Authorization") == "Bearer new-user-jwt", "Refreshed user JWT not used")
        expect(calls[1].httpBody == calls[3].httpBody, "Retry changed report ID/content")
        var requests = 0
        let cached = FeedbackService(configuration: config, transport: { request in
            requests += 1; return try reply(request.url!, fixture.id)
        }, loadSession: { saved })
        try await cached.send(fixture)
        expect(requests == 1, "Persisted session was not reused")
        let wrongReceipt = FeedbackService(configuration: config, transport: { request in
            try reply(request.url!, "wrong-receipt")
        }, loadSession: { saved })
        do { try await wrongReceipt.send(fixture); preconditionFailure("Wrong receipt accepted") }
        catch FeedbackError.wrongReceipt { checks += 1 }
        var elsewhere = fixture; elsewhere.destination = "https://other.supabase.co"
        do { try await cached.send(elsewhere); preconditionFailure("Cross-project report sent") }
        catch FeedbackError.differentDestination { checks += 1 }
        expect(requests == 1, "Wrong destination made a network call")
        let disabled = FeedbackService(configuration: FeedbackConfiguration(schemaVersion: 1, projectURL: "", publishableKey: ""), transport: { _ in
            preconditionFailure("Unconfigured service attempted network")
        })
        do { try await disabled.send(fixture); preconditionFailure("Unconfigured service accepted report") }
        catch FeedbackError.notConfigured { checks += 1 }
        let original = try LexiconImporter.decode(Data(contentsOf: URL(fileURLWithPath: "ArabicRootTranslator/ArabicRootTranslator/roots.json")))
        let entry = original.project().first { $0.id == "كتب" }!, form = entry.forms.first { $0.number == 1 }!
        let section = form.conjugation!.first { $0.id == "jussive" }!, row = section.rows.first { $0.id == "3ms" }!
        let context = FeedbackContext.inflection(entry: entry, form: form, section: section, row: row)
        expect(context.cellID == fixture.context.cellID && context.generatorVersion == fixture.context.generatorVersion, "Projection lost feedback identity")
        expect(context.senseRevision == 1 && context.senseID == form.id && context.datasetVersion == original.datasetVersion, "Feedback lost dataset/sense revision")
        print("PASS: \(checks) Swift feedback context, validation, public-key, persistence and auth/retry checks")
    }
}
