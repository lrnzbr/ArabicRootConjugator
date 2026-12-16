import Foundation
import Security

enum FeedbackCategory: String, Codable, CaseIterable, Identifiable {
    case arabicForm, meaning, example, missingData, other
    var id: String { rawValue }
    var title: String {
        switch self {
        case .arabicForm: return "Arabic form looks wrong"
        case .meaning: return "Meaning needs work"
        case .example: return "Example needs work"
        case .missingData: return "Something is missing"
        case .other: return "Something else"
        }
    }
}
struct FeedbackContext: Codable, Equatable, Identifiable {
    var id: String { senseID + ":" + target + ":" + (cellID ?? "") }
    var datasetVersion: String
    var root: String
    var lexemeID: String
    var senseID: String
    var senseRevision: Int
    var target: String
    var cellID: String?
    var cellLabel: String?
    var displayedText: String
    var generatorVersion: String?
    var sourceURL: String?
    static func meaning(entry: RootEntry, form: LexicalForm) -> Self {
        Self(datasetVersion: form.datasetVersion ?? "", root: entry.id, lexemeID: form.lexemeID,
             senseID: form.id, senseRevision: form.senseRevision ?? 0, target: "sense", displayedText: form.meaning, sourceURL: form.source)
    }
    static func inflection(entry: RootEntry, form: LexicalForm, section: ConjugationSection, row: ConjugationRow) -> Self {
        var context = meaning(entry: entry, form: form)
        context.target = "inflection"; context.cellID = row.features?.key ?? section.id + ":" + row.id
        context.cellLabel = section.title + " · " + row.label
        context.displayedText = row.variants.map(\.text).joined(separator: " / ")
        context.generatorVersion = row.generatorVersion
        return context
    }
    static func inflection(entry: RootEntry, form: LexicalForm, features: InflectionFeatures, text: String?) -> Self {
        var context = meaning(entry: entry, form: form)
        context.target = "inflection"; context.cellID = features.key; context.displayedText = text ?? ""
        context.cellLabel = features == .pastHe ? "Past · he" : (features == .presentHe ? "Present · he" : "Imperative · you (m. sg.)")
        return context
    }
}
struct FeedbackReport: Codable, Identifiable, Equatable {
    var schemaVersion = 1
    var id = UUID().uuidString.lowercased()
    var createdAt = ISO8601DateFormatter().string(from: Date())
    var context: FeedbackContext
    var category: FeedbackCategory
    var comment: String
    var suggestedText: String
    var delivery = "queued"
    var destination: String?
    var lastError: String?
    var submittedAt: String?

    func validate() throws {
        guard !context.datasetVersion.isEmpty, context.senseRevision > 0 else { throw FeedbackError.entryNeedsRefresh }
        let timestamp = ISO8601DateFormatter()
        timestamp.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard schemaVersion == 1, UUID(uuidString: id) != nil, ["queued", "submitted", "draft"].contains(delivery),
              !comment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, comment.utf8.count <= 8000,
              suggestedText.utf8.count <= 2000, context.senseRevision > 0,
              ["sense", "inflection", "example"].contains(context.target),
              !context.datasetVersion.isEmpty, !context.root.isEmpty, !context.lexemeID.isEmpty, !context.senseID.isEmpty,
              context.target != "inflection" || context.cellID?.isEmpty == false,
              (ISO8601DateFormatter().date(from: createdAt) ?? timestamp.date(from: createdAt)) != nil else { throw FeedbackError.invalidReport }
        guard try JSONEncoder().encode(context).count <= 8192 else { throw FeedbackError.invalidReport }
    }
    func rpcBody() throws -> Data {
        try validate()
        struct Body: Encodable {
            var p_id: String; var p_context: FeedbackContext; var p_category: String
            var p_comment: String; var p_suggestion: String; var p_client_created_at: String
        }
        return try JSONEncoder().encode(Body(p_id: id, p_context: context, p_category: category.rawValue,
            p_comment: comment, p_suggestion: suggestedText, p_client_created_at: createdAt))
    }
}
struct TranslationSuggestion: Codable, Identifiable, Equatable {
    var id = UUID().uuidString.lowercased()
    var root: String
    var lemma: String
    var translation: String
    var evidence: String
    var destination: String
    var submitted = false
    var lastError: String?
    func validate() throws {
        guard UUID(uuidString: id) != nil, root.count == 3, root.allSatisfy({ RootLexicon.radicals.contains(String($0)) }),
              (1...200).contains(lemma.trimmingCharacters(in: .whitespacesAndNewlines).count),
              (1...2000).contains(translation.trimmingCharacters(in: .whitespacesAndNewlines).count),
              (3...8000).contains(evidence.trimmingCharacters(in: .whitespacesAndNewlines).count) else { throw FeedbackError.invalidReport }
    }
}

enum TranslationArchive {
    static func validate(_ values: [TranslationSuggestion]) throws {
        try values.forEach { try $0.validate() }
        guard Set(values.map(\.id)).count == values.count else { throw FeedbackError.storage }
    }
    static func load(from url: URL) throws -> [TranslationSuggestion] {
        let values = try JSONDecoder().decode([TranslationSuggestion].self, from: Data(contentsOf: url))
        try validate(values); return values
    }
    static func save(_ values: [TranslationSuggestion], to url: URL) throws {
        try validate(values)
        let data = try JSONEncoder().encode(values)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}

enum FeedbackError: Error, LocalizedError {
    case invalidReport, notConfigured, connection, authentication, service, wrongReceipt, differentDestination, credentials, storage, entryNeedsRefresh
    var errorDescription: String? {
        switch self {
        case .invalidReport: return "Add a short description of what needs correcting."
        case .notConfigured: return "The review connection is not ready yet. Your report is saved on this device."
        case .connection: return "Couldn't connect. Your report is saved and can be retried."
        case .authentication: return "The review connection needs attention. Your report is saved on this device."
        case .service: return "The review service couldn't accept the report yet. Please retry later."
        case .wrongReceipt: return "Delivery wasn't confirmed. Your saved report can be retried safely."
        case .differentDestination: return "This report belongs to a different beta connection."
        case .credentials: return "The device couldn't save its review session. Please retry."
        case .storage: return "This device couldn't save the report. Please keep your note and try again."
        case .entryNeedsRefresh: return "Refresh the dictionary before reporting this entry."
        }
    }
}
struct FeedbackConfiguration: Codable {
    var schemaVersion: Int
    var projectURL: String
    var publishableKey: String
    var isConfigured: Bool {
        guard schemaVersion == 1, let url = URL(string: projectURL), url.scheme == "https",
              let host = url.host, host.hasSuffix(".supabase.co"), url.path.isEmpty || url.path == "/",
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil else { return false }
        return publishableKey.hasPrefix("sb_publishable_") && publishableKey.count > 20
    }
    static let bundled: Self = {
        guard let url = Bundle.main.url(forResource: "feedback-config", withExtension: "json"),
              let data = try? Data(contentsOf: url), let value = try? JSONDecoder().decode(Self.self, from: data) else {
            return Self(schemaVersion: 1, projectURL: "", publishableKey: "")
        }
        return value
    }()
}

// The public key identifies the app. The user's anonymous JWT authorizes every
// database request under RLS. No service/secret key belongs in this client.
actor FeedbackService {
    static let bundled: FeedbackService = {
        let c = FeedbackConfiguration.bundled
        return FeedbackService(configuration: c,
            loadSession: { try FeedbackKeychain.read(account: c.projectURL) },
            saveSession: { try FeedbackKeychain.write($0, account: c.projectURL) })
    }()

    struct Session: Codable {
        var access_token: String
        var refresh_token: String
        var expires_at: TimeInterval
    }
    typealias Transport = (URLRequest) async throws -> (Data, HTTPURLResponse)
    let configuration: FeedbackConfiguration
    private let transport: Transport
    private let loadSession: () throws -> Data?
    private let saveSession: (Data) throws -> Void
    private var session: Session?
    private var authenticating: Task<Session, Error>?

    init(configuration: FeedbackConfiguration,
         transport: @escaping Transport = { request in
             let (data, response) = try await URLSession.shared.data(for: request)
             guard let response = response as? HTTPURLResponse else { throw FeedbackError.connection }
             return (data, response)
         }, loadSession: @escaping () throws -> Data? = { nil }, saveSession: @escaping (Data) throws -> Void = { _ in }) {
        self.configuration = configuration; self.transport = transport
        self.loadSession = loadSession; self.saveSession = saveSession
    }
    func send(_ report: FeedbackReport) async throws {
        guard report.delivery == "queued" else { throw FeedbackError.invalidReport }
        guard configuration.isConfigured else { throw FeedbackError.notConfigured }
        guard report.destination == nil || report.destination == configuration.projectURL else { throw FeedbackError.differentDestination }
        let body = try report.rpcBody()
        let token = try await accessToken()
        var response = try await request(path: "rest/v1/rpc/submit_feedback", body: body, token: token)
        if response.1.statusCode == 401 {
            let refreshedToken = try await accessToken(refresh: true)
            response = try await request(path: "rest/v1/rpc/submit_feedback", body: body, token: refreshedToken)
        }
        guard (200...299).contains(response.1.statusCode) else { throw FeedbackError.service }
        guard let receipt = try? JSONDecoder().decode(String.self, from: response.0), receipt.lowercased() == report.id else { throw FeedbackError.wrongReceipt }
    }
    func submitTranslation(id: String, root: String, lemma: String, translation: String, evidence: String) async throws {
        guard configuration.isConfigured else { throw FeedbackError.notConfigured }
        let payload = ["root": root, "lemma": lemma, "translation": translation, "evidence": evidence, "language": "en"]
        let body = try JSONSerialization.data(withJSONObject: ["p_id": id, "p_payload": payload])
        var response = try await request(path: "rest/v1/rpc/submit_translation", body: body, token: accessToken())
        if response.1.statusCode == 401 {
            response = try await request(path: "rest/v1/rpc/submit_translation", body: body, token: accessToken(refresh: true))
        }
        guard (200...299).contains(response.1.statusCode) else { throw FeedbackError.service }
        guard let receipt = try? JSONDecoder().decode(String.self, from: response.0), receipt.lowercased() == id.lowercased() else { throw FeedbackError.wrongReceipt }
    }
    private func accessToken(refresh: Bool = false) async throws -> String {
        if let authenticating { return try await authenticating.value.access_token }
        if session == nil, let data = try loadSession() { session = try JSONDecoder().decode(Session.self, from: data) }
        if !refresh, let session, session.expires_at > Date().timeIntervalSince1970 + 60 { return session.access_token }
        let previous = session
        let task = Task { try await self.authenticate(previous: previous) }
        authenticating = task
        do {
            let current = try await task.value; session = current; authenticating = nil
            return current.access_token
        } catch { authenticating = nil; throw error }
    }
    private func authenticate(previous: Session?) async throws -> Session {
        let path: String, body: Data
        if let session = previous {
            path = "auth/v1/token?grant_type=refresh_token"
            body = try JSONSerialization.data(withJSONObject: ["refresh_token": session.refresh_token])
        } else { path = "auth/v1/signup"; body = Data("{}".utf8) }
        let response = try await request(path: path, body: body)
        struct AuthResponse: Decodable {
            var access_token: String; var refresh_token: String; var expires_at: TimeInterval?; var expires_in: TimeInterval?
        }
        guard (200...299).contains(response.1.statusCode), let auth = try? JSONDecoder().decode(AuthResponse.self, from: response.0),
              !auth.access_token.isEmpty, !auth.refresh_token.isEmpty,
              let expires = auth.expires_at ?? auth.expires_in.map({ Date().timeIntervalSince1970 + $0 }) else { throw FeedbackError.authentication }
        let newSession = Session(access_token: auth.access_token, refresh_token: auth.refresh_token, expires_at: expires)
        try saveSession(JSONEncoder().encode(newSession))
        return newSession
    }
    private func request(path: String, body: Data, token: String? = nil) async throws -> (Data, HTTPURLResponse) {
        guard let base = URL(string: configuration.projectURL + (configuration.projectURL.hasSuffix("/") ? "" : "/")),
              let url = URL(string: path, relativeTo: base)?.absoluteURL else { throw FeedbackError.notConfigured }
        var request = URLRequest(url: url); request.httpMethod = "POST"; request.httpBody = body; request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(configuration.publishableKey, forHTTPHeaderField: "apikey")
        if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        do { return try await transport(request) } catch { throw FeedbackError.connection }
    }
}

enum FeedbackKeychain {
    static func read(account: String) throws -> Data? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "dev.lorenzobrown.juthoor.feedback", kSecAttrAccount as String: account,
            kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw FeedbackError.credentials }
        return result as? Data
    }
    static func write(_ data: Data, account: String) throws {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "dev.lorenzobrown.juthoor.feedback", kSecAttrAccount as String: account]
        let status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var item = query; item[kSecValueData as String] = data
            item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else { throw FeedbackError.credentials }
        } else if status != errSecSuccess { throw FeedbackError.credentials }
    }
}
