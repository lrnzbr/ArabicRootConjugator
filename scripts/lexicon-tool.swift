import Foundation

@main
struct LexiconTool {
    static func main() {
        do {
            let args = Array(CommandLine.arguments.dropFirst())
            guard args.count >= 2 else {
                throw LexiconValidationError(issues: ["Usage: lexicon-tool validate INPUT | migrate INPUT OUTPUT | project INPUT OUTPUT"])
            }
            let document = try LexiconImporter.decode(Data(contentsOf: URL(fileURLWithPath: args[1])))
            switch args[0] {
            case "validate":
                print("Valid schema v\(document.schemaVersion): \(document.roots.count) roots, \(document.lexemes.count) lexemes, \(document.senses.count) senses, \(document.inflectedForms.count) inflection records")
            case "migrate", "project":
                guard args.count == 3 else { throw LexiconValidationError(issues: ["Output path is required"] ) }
                let data: Data
                if args[0] == "migrate" { data = try LexiconImporter.encode(document) }
                else {
                    let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
                    data = try encoder.encode(document.project())
                }
                try (data + Data("\n".utf8)).write(to: URL(fileURLWithPath: args[2]), options: .atomic)
            default: throw LexiconValidationError(issues: ["Unknown command: \(args[0])"])
            }
        } catch {
            FileHandle.standardError.write(Data("\(error)\n".utf8)); exit(1)
        }
    }
}
