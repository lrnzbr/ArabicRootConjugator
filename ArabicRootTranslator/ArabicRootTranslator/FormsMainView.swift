import SwiftUI

struct FormsMainView: View {
    var rootLetters: RootConjugation
    @AppStorage("savedRoots") private var savedRoots = ""
    @State private var showOtherForms = false
    private var isSaved: Bool { savedRoots.split(separator: "|").contains(Substring(rootLetters.key)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if let entry = RootLexicon.lookup(rootLetters.key) {
                    HStack {
                        Eyebrow(text: "The root family")
                        Spacer()
                        Button(action: toggleSaved) { Image(systemName: isSaved ? "bookmark.fill" : "bookmark") }
                            .font(.title3).padding(12)
                            .accessibilityLabel(isSaved ? "Remove saved root" : "Save root")
                    }
                    Text(entry.displayRoot).font(.system(size: 62)).frame(maxWidth: .infinity).padding(.vertical, 8)
                    Text(entry.transliteration).font(.subheadline.monospaced()).foregroundStyle(Palette.muted).frame(maxWidth: .infinity)
                    Text(entry.meaning).font(.system(size: 33, design: .serif))
                    Text(entry.note).foregroundStyle(Palette.muted).lineSpacing(4)
                    Text(entry.kind).font(.caption.weight(.medium)).padding(.horizontal, 13).padding(.vertical, 8)
                        .background(Palette.sage, in: Capsule())
                    HStack { Text("Follow the forms").font(.title3.bold()); Spacer(); Text("\(entry.forms.count) in this sample").font(.caption).foregroundStyle(Palette.muted) }
                    ForEach(entry.forms) { form in
                        NavigationLink { VerbTensesView(entry: entry, form: form) } label: {
                            HStack(spacing: 18) {
                                Text(form.roman).font(.system(size: 15, design: .serif)).frame(width: 35, height: 40)
                                    .background(Palette.sage.opacity(0.6), in: RoundedRectangle(cornerRadius: 10))
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(form.meaning).font(.headline)
                                    Text(form.transliteration).font(.caption).foregroundStyle(Palette.muted)
                                }
                                Spacer()
                                Text(form.arabic).font(.system(size: 30))
                                Image(systemName: "chevron.right").font(.caption)
                            }.padding(18).background(.white, in: RoundedRectangle(cornerRadius: 20))
                        }.buttonStyle(.plain)
                    }
                    DisclosureGroup("Other forms I–X", isExpanded: $showOtherForms) {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("No entry in this sample does not mean the form is impossible or unattested.").font(.footnote)
                            ForEach((1...10).filter { number in !entry.forms.contains { $0.number == number } }, id: \.self) { number in
                                HStack { Text("Form \(LexicalForm.numerals[number - 1])"); Spacer(); Text(entry.availabilityLabel(for: number)).font(.caption) }
                            }
                        }.foregroundStyle(Palette.muted).padding(.top, 15)
                    }
                    Text("Dictionary drafts · awaiting Arabic editorial review. Source details appear with each meaning. Recorded example sentences are original learning examples.")
                        .font(.caption).foregroundStyle(Palette.muted)
                    if let source = entry.source, let url = URL(string: source) {
                        Link("Root reference ↗", destination: url).font(.caption)
                    }
                } else {
                    Image(systemName: "leaf").font(.system(size: 40)).padding(.top, 45)
                    Text(rootLetters.key.map(String.init).joined(separator: " · ")).font(.system(size: 55))
                    Text("A root to explore later.").font(.system(size: 35, design: .serif))
                    Text("This combination is not in our small sample dictionary. That does not tell us whether it is a real root. Try كتب, علم or قول to explore the preview.")
                        .foregroundStyle(Palette.muted)
                    ForEach(RootLexicon.entries) { entry in
                        let letters = entry.id.map(String.init)
                        NavigationLink(entry.displayRoot + " — " + entry.meaning) {
                            FormsMainView(rootLetters: RootConjugation(letter1: letters[0], letter2: letters[1], letter3: letters[2]))
                        }.padding(.vertical, 10)
                    }
                }
            }.padding(24)
        }.background(Palette.paper).navigationTitle("Root explorer").navigationBarTitleDisplayMode(.inline)
            .toolbar(.visible, for: .navigationBar)
    }

    private func toggleSaved() {
        var roots = Set(savedRoots.split(separator: "|").map(String.init))
        if roots.contains(rootLetters.key) { roots.remove(rootLetters.key) } else { roots.insert(rootLetters.key) }
        savedRoots = roots.sorted().joined(separator: "|")
    }
}
