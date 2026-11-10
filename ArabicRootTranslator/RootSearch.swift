import Foundation

enum RootInput {
    // Compatibility shaping and vowel marks do not change root identity. Hamza
    // seats and final weak consonants do; only a dictionary alias may map them.
    static func normalize(_ text: String) -> String {
        let shaped = text.precomposedStringWithCompatibilityMapping
        return String(String.UnicodeScalarView(shaped.unicodeScalars.filter { scalar in
            let n = scalar.value
            let vowel = (0x0610...0x061A).contains(n) || (0x064B...0x0653).contains(n)
                || (0x0656...0x065F).contains(n) || n == 0x0670 || (0x06D6...0x06ED).contains(n)
            return !vowel && n != 0x0640 && n != 0x00B7 && !scalar.properties.isWhitespace
        }))
    }
    static func isRoot(_ normalized: String) -> Bool {
        normalized.unicodeScalars.count == 3 && normalized.unicodeScalars.allSatisfy {
            "ءابتثجحخدذرزسشصضطظعغفقكلمنهويأإؤئآى".unicodeScalars.contains($0)
        }
    }
}

struct RootSearchIndex {
    private var entries: [RootEntry]
    private var keys: [String: Set<String>] = [:]
    init(entries: [RootEntry]) {
        self.entries = entries
        for entry in entries {
            for alias in [entry.id] + entry.aliases {
                keys[RootInput.normalize(alias), default: []].insert(entry.id)
            }
        }
    }
    func lookup(_ query: String) -> RootEntry? {
        guard let matches = keys[RootInput.normalize(query)], matches.count == 1, let id = matches.first else { return nil }
        return entries.first { $0.id == id }
    }
    func suggestions(_ query: String, limit: Int = 3) -> [RootEntry] {
        let normalized = RootInput.normalize(query)
        guard !normalized.isEmpty else { return [] }
        let ids = keys.filter { $0.key.hasPrefix(normalized) }.values.reduce(into: Set<String>()) { $0.formUnion($1) }
        return Array(entries.filter { ids.contains($0.id) }.prefix(max(0, limit)))
    }
}
