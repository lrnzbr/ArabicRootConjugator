import Foundation

@main
struct SearchChecks {
    struct InputCase: Decodable { var input: String; var normalized: String; var valid: Bool }
    static func main() throws {
        let cases = try JSONDecoder().decode([InputCase].self, from: Data(contentsOf: URL(fileURLWithPath: "tests/fixtures/root-input-cases.json")))
        for c in cases {
            let normalized = RootInput.normalize(c.input)
            precondition(normalized == c.normalized, "Normalization differs for \(c.input)")
            precondition(RootInput.isRoot(normalized) == c.valid, "Validation differs for \(c.input)")
        }
        let pilot = try LexiconImporter.decode(Data(contentsOf: URL(fileURLWithPath: "data/pilot/lexicon.json"))).project()
        let index = RootSearchIndex(entries: pilot)
        precondition(index.lookup(" كَـتَبَ ")?.id == "كتب")
        precondition(index.lookup("أَكَلَ")?.id == "ءكل")
        precondition(index.lookup("اكل") == nil && index.lookup("إكل") == nil)
        precondition(index.lookup("رمى") == nil && index.lookup("رَمِي")?.id == "رمي")
        precondition(index.lookup("لتب") == nil)
        precondition(index.suggestions("أ").map(\.id) == ["ءكل"])
        precondition(index.suggestions("ك").map(\.id) == ["كتب"])
        precondition(index.suggestions("").isEmpty && index.suggestions("ك", limit: 0).isEmpty)
        var ambiguous = pilot
        ambiguous[0].aliases.append("أكل")
        precondition(RootSearchIndex(entries: ambiguous).lookup("أكل") == nil, "Ambiguous alias chose an arbitrary root")
        print("PASS: \(cases.count * 2 + 9) Swift root normalization, alias, identity and suggestion checks")
    }
}
