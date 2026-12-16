import Foundation
@main struct TranslationChecks {
    static var checks = 0
    static func expect(_ value: Bool, _ message: String) { precondition(value, message); checks += 1 }
    static func main() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("translations.json")
        var item = TranslationSuggestion(root: "درس", lemma: "درس", translation: "to study", evidence: "Synthetic evidence", destination: "https://fixture.supabase.co")
        try TranslationArchive.save([item], to: file)
        let restored = try TranslationArchive.load(from: file)
        expect(restored == [item], "Saved suggestion ID, destination or payload changed on relaunch")
        let before = try Data(contentsOf: file)
        do { try TranslationArchive.save([item,item], to: file); preconditionFailure("Duplicate IDs accepted") } catch { checks += 1 }
        expect(try Data(contentsOf: file) == before, "Failed validation overwrote the saved queue")
        for invalid in ["", "ab", "درا", "درسx"] {
            var bad = item; bad.root = invalid
            do { try bad.validate(); preconditionFailure("Invalid root accepted") } catch { checks += 1 }
        }
        item.lastError = "Synthetic offline failure"
        try TranslationArchive.save([item], to: file)
        expect(try TranslationArchive.load(from: file)[0].id == restored[0].id, "Retry lost original UUID")
        item.submitted = true; item.lastError = nil
        try TranslationArchive.save([item], to: file)
        expect(try TranslationArchive.load(from: file)[0].submitted, "Confirmed delivery status lost")
        let corrupt = Data("not json".utf8); try corrupt.write(to: file)
        do { _ = try TranslationArchive.load(from: file); preconditionFailure("Corrupt archive accepted") } catch { checks += 1 }
        expect(try Data(contentsOf: file) == corrupt, "Reading corrupt storage destroyed recoverable bytes")
        print("PASS: \(checks) translation persistence, recovery, validation and retry identity checks")
    }
}
