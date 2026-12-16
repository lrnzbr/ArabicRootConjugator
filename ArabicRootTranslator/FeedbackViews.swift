import SwiftUI

@MainActor
final class FeedbackOutbox: ObservableObject {
    static let shared = FeedbackOutbox()
    @Published private(set) var reports: [FeedbackReport] = []
    @Published private(set) var isSending = false
    @Published private(set) var storageError: String?
    private let file: URL
    private let service: FeedbackService
    private var readable = true

    private init() {
        service = FeedbackService.bundled
        file = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Juthoor/feedback.json")
        if FileManager.default.fileExists(atPath: file.path) {
            do {
                reports = try JSONDecoder().decode([FeedbackReport].self, from: Data(contentsOf: file))
                try reports.forEach { try $0.validate() }
            } catch {
                readable = false; reports = []; storageError = "Earlier reports couldn't be loaded. They have been kept on this device."
            }
        }
    }
    func add(context: FeedbackContext, category: FeedbackCategory, comment: String, suggestion: String) throws -> String {
        guard readable else { throw FeedbackError.storage }
        var report = FeedbackReport(context: context, category: category,
            comment: comment.trimmingCharacters(in: .whitespacesAndNewlines), suggestedText: suggestion.trimmingCharacters(in: .whitespacesAndNewlines))
        if FeedbackConfiguration.bundled.isConfigured { report.destination = FeedbackConfiguration.bundled.projectURL }
        try report.validate()
        try persist(reports + [report]); reports.append(report)
        return report.id
    }
    func flush() async {
        guard !isSending, readable else { return }
        isSending = true; defer { isSending = false }
        for id in reports.filter({ $0.delivery == "queued" }).map(\.id) {
            guard let index = reports.firstIndex(where: { $0.id == id }) else { continue }
            var report = reports[index]
            do {
                if report.destination == nil && FeedbackConfiguration.bundled.isConfigured {
                    report.destination = FeedbackConfiguration.bundled.projectURL
                }
                try await service.send(report)
                report.delivery = "submitted"; report.lastError = nil
                report.submittedAt = ISO8601DateFormatter().string(from: Date())
            } catch {
                report.lastError = (error as? FeedbackError)?.errorDescription ?? FeedbackError.connection.errorDescription
            }
            var updated = reports; updated[index] = report
            do { try persist(updated); reports = updated }
            catch { storageError = FeedbackError.storage.errorDescription; break }
        }
    }
    func hold(_ id: String) throws {
        guard !isSending, let index = reports.firstIndex(where: { $0.id == id && $0.delivery == "queued" }) else { return }
        var updated = reports; updated[index].delivery = "draft"; updated[index].lastError = nil
        try persist(updated); reports = updated
    }
    func resume(_ id: String) throws {
        guard !isSending, let index = reports.firstIndex(where: { $0.id == id && $0.delivery == "draft" }) else { return }
        var updated = reports; updated[index].delivery = "queued"
        try persist(updated); reports = updated
    }
    private func persist(_ values: [FeedbackReport]) throws {
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(values).write(to: file, options: .atomic)
        } catch { storageError = FeedbackError.storage.errorDescription; throw FeedbackError.storage }
    }
}

struct FeedbackReportView: View {
    var context: FeedbackContext
    @StateObject private var store = FeedbackOutbox.shared
    @Environment(\.dismiss) private var dismiss
    @State private var category: FeedbackCategory
    @State private var comment = ""
    @State private var suggestion = ""
    @State private var reportID: String?
    @State private var error: String?
    @State private var saving = false
    init(context: FeedbackContext) {
        self.context = context
        _category = State(initialValue: context.target == "inflection" ? (context.displayedText.isEmpty ? .missingData : .arabicForm) : .meaning)
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("What you're reviewing") {
                    Text(context.root.map(String.init).joined(separator: " · ")).font(.title2)
                    if let label = context.cellLabel { Text(label).font(.subheadline) }
                    Text(context.displayedText.isEmpty ? "An unrecorded form" : context.displayedText)
                        .font(context.target == "inflection" && !context.displayedText.isEmpty ? .system(size: 34) : .body)
                }
                if let storageError = store.storageError { Text(storageError).font(.footnote).foregroundStyle(.red) }
                if let reportID, let report = store.reports.first(where: { $0.id == reportID }) {
                    Section {
                        Label(report.delivery == "submitted" ? "Sent for review" : "Saved on this device", systemImage: report.delivery == "submitted" ? "checkmark.circle" : "tray")
                        Text(report.lastError ?? "Thank you. Reports are reviewed before dictionary entries change.").font(.footnote)
                        if report.delivery == "queued" {
                            Button("Retry sending") { Task { await store.flush() } }.disabled(store.isSending)
                            Button("Keep on this device") { do { try store.hold(report.id) } catch { self.error = error.localizedDescription } }.disabled(store.isSending)
                        }
                        if report.delivery == "draft" { Text("Kept on this device. Resume sending from Your reports when you're ready.").font(.footnote) }
                        Button("Done") { dismiss() }
                    }
                } else {
                    Section("Tell us what needs work") {
                        Picker("Issue", selection: $category) { ForEach(FeedbackCategory.allCases) { Text($0.title).tag($0) } }
                        TextField("What did you notice?", text: $comment, axis: .vertical).lineLimit(3...8)
                            .accessibilityLabel("What did you notice?")
                        TextField("Suggested correction (optional)", text: $suggestion, axis: .vertical).lineLimit(2...5)
                        Text("No account form needed. Your report includes the exact entry and stays saved if sending fails.")
                            .font(.footnote).foregroundStyle(Palette.muted)
                        if let error { Text(error).font(.footnote).foregroundStyle(.red) }
                        Button(saving ? "Sending…" : "Send report") {
                            saving = true
                            do {
                                reportID = try store.add(context: context, category: category, comment: comment, suggestion: suggestion)
                                Task { await store.flush(); saving = false }
                            } catch { self.error = error.localizedDescription; saving = false }
                        }.disabled(saving || comment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }.navigationTitle("Report an inconsistency").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }.tint(Palette.green)
    }
}

struct FeedbackInboxView: View {
    @StateObject private var store = FeedbackOutbox.shared
    var body: some View {
        List {
            if let error = store.storageError { Text(error) }
            if store.reports.isEmpty { Text("No reports yet. Flag a meaning or a conjugation form to tell us what needs work.") }
            ForEach(store.reports.reversed()) { report in
                VStack(alignment: .leading, spacing: 8) {
                    Text(report.context.root + " · " + report.category.title).font(.headline)
                    Text(report.context.displayedText.isEmpty ? "Unrecorded form" : report.context.displayedText)
                    if let label = report.context.cellLabel { Text(label).font(.caption).foregroundStyle(Palette.muted) }
                    Text(report.comment).font(.subheadline)
                    if !report.suggestedText.isEmpty { Text("Suggested: " + report.suggestedText).font(.subheadline) }
                    Text(report.delivery == "submitted" ? "Sent for review" : (report.delivery == "draft" ? "Kept on this device" : "Waiting to send")).font(.caption).foregroundStyle(Palette.muted)
                    if let error = report.lastError { Text(error).font(.caption).foregroundStyle(Palette.muted) }
                    if report.delivery == "queued" { Button("Keep on this device") { try? store.hold(report.id) }.disabled(store.isSending) }
                    if report.delivery == "draft" { Button("Send this report") { do { try store.resume(report.id); Task { await store.flush() } } catch { } }.disabled(store.isSending) }
                }.padding(.vertical, 6)
            }
            if store.reports.contains(where: { $0.delivery == "queued" }) {
                Button(store.isSending ? "Sending…" : "Retry queued reports") { Task { await store.flush() } }.disabled(store.isSending)
            }
            Text("Reports are suggestions. Sending one does not change an entry or approve a generated form.").font(.footnote).foregroundStyle(Palette.muted)
        }.navigationTitle("Your reports").task { await store.flush() }
    }
}


@MainActor
final class TranslationOutbox: ObservableObject {
    static let shared = TranslationOutbox()
    @Published private(set) var suggestions: [TranslationSuggestion] = []
    @Published private(set) var sendingID: String?
    @Published private(set) var storageError: String?
    private var readable = true
    private let file: URL
    private let service: FeedbackService
    private init() {
        service = FeedbackService.bundled
        file = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Juthoor/translations.json")
        if FileManager.default.fileExists(atPath: file.path) {
            do { suggestions = try TranslationArchive.load(from: file) }
            catch { readable = false; storageError = "Earlier suggestions could not be loaded. They have been kept on this device." }
        }
    }
    private func persist(_ values: [TranslationSuggestion]) throws {
        guard readable else { throw FeedbackError.storage }
        try TranslationArchive.save(values, to: file)
        suggestions = values
    }
    func add(root: String, lemma: String, translation: String, evidence: String) throws -> String {
        let item = TranslationSuggestion(root: root, lemma: lemma, translation: translation, evidence: evidence, destination: FeedbackConfiguration.bundled.projectURL)
        try item.validate(); try persist(suggestions + [item]); return item.id
    }
    func send(_ id: String) async {
        guard sendingID == nil, readable, var item = suggestions.first(where: { $0.id == id }), !item.submitted else { return }
        sendingID = id; defer { sendingID = nil }
        do {
            guard item.destination == FeedbackConfiguration.bundled.projectURL else { throw FeedbackError.differentDestination }
            try await service.submitTranslation(id: item.id, root: item.root, lemma: item.lemma, translation: item.translation, evidence: item.evidence)
            item.submitted = true; item.lastError = nil
        } catch { item.lastError = ((error as? FeedbackError)?.errorDescription ?? "Delivery was not confirmed. Retry this saved suggestion.").replacingOccurrences(of: "report", with: "suggestion") }
        do { try persist(suggestions.map { $0.id == id ? item : $0 }) }
        catch { storageError = "Could not save delivery status. Your saved suggestion can be retried safely." }
    }
}

struct TranslationSuggestionView: View {
    @State var root: String = ""
    @State var lemma: String = ""
    @State private var translation = ""
    @State private var evidence = ""
    @State private var savedID: String?
    @State private var message = ""
    @ObservedObject private var store = TranslationOutbox.shared
    private var saved: TranslationSuggestion? { store.suggestions.first { $0.id == savedID } }
    var body: some View {
        Form {
            Section("Your translation") {
                TextField("Three root consonants", text: $root).accessibilityLabel("Three root consonants").textInputAutocapitalization(.never).autocorrectionDisabled()
                TextField("Arabic word", text: $lemma).accessibilityLabel("Arabic word").textInputAutocapitalization(.never).autocorrectionDisabled()
                TextField("English translation", text: $translation, axis: .vertical).accessibilityLabel("English translation")
                TextField("Source, usage example or explanation", text: $evidence, axis: .vertical).accessibilityLabel("Source, usage example or explanation")
            }.disabled(savedID != nil)
            Section {
                Text("A trusted expert will review your suggestion before it is published. Suggestions are saved on this device before sending. Approved translations and source details are public.")
                if let error = store.storageError { Text(error) }
                if !message.isEmpty { Text(message) }
                if let saved {
                    Text(saved.submitted ? "Sent for expert review" : "Saved on this device · waiting to send")
                    if let error = saved.lastError { Text(error) }
                    if !saved.submitted { Button("Retry saved suggestion") { Task { await store.send(saved.id) } }.disabled(store.sendingID != nil) }
                    NavigationLink("Your suggestions") { TranslationInboxView() }
                } else {
                    Button("Send for expert review") {
                        do {
                            let id = try store.add(root: RootInput.normalize(root), lemma: lemma, translation: translation, evidence: evidence)
                            savedID = id; Task { await store.send(id) }
                        } catch { message = "Could not save your suggestion. Check the field lengths and keep your text until it is saved." }
                    }.disabled(store.sendingID != nil || translation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || evidence.count < 3 || !RootInput.isRoot(RootInput.normalize(root)) || lemma.isEmpty)
                }
                if store.sendingID != nil { ProgressView("Sending…") }
            }
        }.navigationTitle("Suggest a translation")
    }
}

struct TranslationInboxView: View {
    @ObservedObject private var store = TranslationOutbox.shared
    var body: some View {
        List {
            if let error = store.storageError { Text(error) }
            if store.suggestions.isEmpty { Text("Your saved translation suggestions will appear here.") }
            ForEach(store.suggestions.reversed()) { item in
                VStack(alignment: .leading, spacing: 8) {
                    Text(item.root + " · " + item.lemma).font(.headline)
                    Text(item.translation)
                    Text(item.submitted ? "Sent for expert review" : "Waiting to send").font(.caption)
                    if let error = item.lastError { Text(error).font(.caption) }
                    if !item.submitted { Button("Retry saved suggestion") { Task { await store.send(item.id) } }.disabled(store.sendingID != nil) }
                }.padding(.vertical, 6)
            }
            Text("Retries keep the original suggestion ID and text. Expert decisions remain on the review service.").font(.footnote)
        }.navigationTitle("Your suggestions")
    }
}

struct CommunityTranslationsView: View {
    struct Published: Decodable, Identifiable {
        var submission_id: String; var root: String; var lemma: String; var translation: String
        var id: String { submission_id }
    }
    @State private var entries: [Published] = []
    @State private var message = ""
    @State private var query = ""
    @State private var offset = 0
    @State private var hasNext = false
    @State private var loading = false
    @State private var requestID = UUID()
    var body: some View {
        List {
            Section {
                NavigationLink("Suggest a new translation") { TranslationSuggestionView() }
                NavigationLink("Your suggestions") { TranslationInboxView() }
                Link("Become an expert · Expert & admin portal", destination: URL(string: "https://lrnzbr.github.io/ArabicRootConjugator/portal/")!)
            }
            Section("Expert-approved community meanings") {
                if entries.isEmpty { Text(message.isEmpty ? "No approved community meanings yet." : message) }
                ForEach(entries) { item in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(item.root + " · " + item.lemma).font(.title2)
                        Text(item.translation)
                        Text("Approved by a trusted expert").font(.caption)
                    }
                }
            }
            Section {
                HStack {
                    Button("Previous page") { offset = max(0, offset - 50); Task { await load() } }.disabled(offset == 0 || loading)
                    Spacer()
                    Text("Page \(offset / 50 + 1)").font(.caption)
                    Spacer()
                    Button("Next page") { offset += 50; Task { await load() } }.disabled(!hasNext || loading)
                }
                if loading { ProgressView("Loading meanings") }
            }
        }.navigationTitle("Community").searchable(text: $query).task(id: query) { await load(reset: true) }.refreshable { await load(reset: true) }
    }
    private func load(reset: Bool = false) async {
        if reset { offset = 0 }
        let current = UUID(); requestID = current; loading = true
        defer { if requestID == current { loading = false } }
        let c = FeedbackConfiguration.bundled
        guard let url = URL(string: c.projectURL + "/rest/v1/rpc/search_published_translations") else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(c.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["p_query": query, "p_offset": offset, "p_limit": 51])
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard requestID == current else { return }
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { throw FeedbackError.service }
            let page = try JSONDecoder().decode([Published].self, from: data)
            hasNext = page.count > 50; entries = Array(page.prefix(50)); message = ""
        } catch {
            guard requestID == current, !Task.isCancelled else { return }
            entries = []; hasNext = false
            message = "Community meanings need a connection. Your bundled dictionary is available offline."
        }
    }
}
