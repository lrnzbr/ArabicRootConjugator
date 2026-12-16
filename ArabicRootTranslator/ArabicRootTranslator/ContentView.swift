import SwiftUI

struct ContentView: View {
    @AppStorage("savedRoots") private var savedRoots = ""
    @State private var first = "ك"
    @State private var second = "ت"
    @State private var third = "ب"
    @State private var path: [RootConjugation] = []
    @State private var rootQuery = ""
    @State private var searchError: String?
    private let searchIndex = RootSearchIndex(entries: RootLexicon.entries)

    var body: some View {
        TabView {
            NavigationStack(path: $path) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 27) {
                        HStack {
                            Label("awzaan", systemImage: "leaf").font(.system(size: 25, weight: .semibold, design: .serif))
                            Spacer()
                            Text("أوزان").font(.title2)
                        }
                        Eyebrow(text: "An Arabic root explorer")
                        Text("Big meanings.\nSmall beginnings.")
                            .font(.system(size: 43, weight: .regular, design: .serif)).tracking(-1.5)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Three letters. A whole family of words.\nChoose a root and see what grows.")
                            .font(.subheadline).foregroundStyle(Palette.muted).lineSpacing(4)
                        VStack(alignment: .leading, spacing: 12) {
                            Eyebrow(text: "Already know the root?")
                            HStack {
                                TextField("e.g. ك ت ب", text: $rootQuery)
                                    .accessibilityLabel("Type an Arabic root")
                                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                                    .submitLabel(.search).onSubmit(lookupRoot)
                                    .font(.title3).padding(12).background(.white, in: RoundedRectangle(cornerRadius: 12))
                                Button("Look up", action: lookupRoot).buttonStyle(.bordered)
                            }
                            if let searchError { Text(searchError).font(.caption).foregroundStyle(Palette.muted) }
                            ForEach(searchIndex.suggestions(rootQuery)) { entry in
                                Button { openRoot(entry.id) } label: {
                                    HStack { Text(entry.displayRoot).font(.title3); Spacer(); Text(entry.meaning).font(.caption) }
                                }.buttonStyle(.plain).padding(.vertical, 5)
                            }
                        }.onChange(of: rootQuery) { _ in searchError = nil }
                        VStack(spacing: 16) {
                            HStack {
                                Eyebrow(text: "Build your root")
                                Spacer()
                                Text("← right to left").font(.caption).foregroundStyle(Palette.muted)
                            }
                            HStack(spacing: 10) {
                                ArabicLetterView(letter: $third, position: 3)
                                ArabicLetterView(letter: $second, position: 2)
                                ArabicLetterView(letter: $first, position: 1)
                            }.environment(\.layoutDirection, .leftToRight)
                            Button {
                                path.append(RootConjugation(letter1: first, letter2: second, letter3: third))
                            } label: {
                                HStack { Spacer(); Text("Conjugate"); Spacer(); Image(systemName: "arrow.right") }
                            }.buttonStyle(PrimaryButton())
                        }
                        VStack(alignment: .leading, spacing: 14) {
                            Eyebrow(text: "A few roots to get you started")
                            NavigationLink("Browse all \(RootLexicon.entries.count) roots") { RootCatalogView() }
                            HStack(spacing: 10) {
                                ForEach(RootLexicon.entries.prefix(3)) { entry in
                                    Button {
                                        let letters = entry.id.map(String.init)
                                        first = letters[0]; second = letters[1]; third = letters[2]
                                    } label: {
                                        VStack(spacing: 7) {
                                            Text(entry.displayRoot).font(.title3)
                                            Text(entry.forms.first?.meaning ?? "").font(.caption)
                                        }.frame(maxWidth: .infinity).padding(.vertical, 15)
                                            .background(Palette.sage.opacity(0.5), in: RoundedRectangle(cornerRadius: 16))
                                    }.buttonStyle(.plain)
                                }
                            }
                        }
                        if let daily = RootLexicon.lookup("علم") {
                            NavigationLink(value: RootConjugation(letter1: "ع", letter2: "ل", letter3: "م")) {
                                VStack(alignment: .leading, spacing: 16) {
                                    Text("THE ROOT SPOTLIGHT").font(.system(size: 10, weight: .medium, design: .monospaced)).tracking(2)
                                    HStack {
                                        Text("A little knowledge.\nA lot of possibility.").font(.system(size: 26, design: .serif))
                                        Spacer()
                                        Text(daily.displayRoot).font(.system(size: 30))
                                    }
                                    Label("Explore knowing, teaching & learning", systemImage: "arrow.up.right").font(.caption)
                                }.padding(23).frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Palette.green, in: RoundedRectangle(cornerRadius: 24)).foregroundStyle(Palette.paper)
                            }.buttonStyle(.plain)
                        }
                        Text("A growing dictionary · \(RootLexicon.entries.count) roots · review pending")
                            .font(.caption2).foregroundStyle(Palette.muted).frame(maxWidth: .infinity)
                    }.padding(24)
                }
                .background(Palette.paper)
                .navigationDestination(for: RootConjugation.self) { FormsMainView(rootLetters: $0) }
                .toolbar(.hidden, for: .navigationBar)
            }.tabItem { Label("Explore", systemImage: "sparkle.magnifyingglass") }
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Eyebrow(text: "Your collection")
                        Text("Words to return to.").font(.system(size: 35, design: .serif))
                        let saved = RootLexicon.entries.filter { savedRoots.split(separator: "|").contains(Substring($0.id)) }
                        if saved.isEmpty {
                            Text("Your collection starts with a little curiosity. Open a root and tap the bookmark to save it here.")
                                .foregroundStyle(Palette.muted).padding(.vertical, 30)
                        }
                        ForEach(saved) { entry in
                            NavigationLink {
                                let letters = entry.id.map(String.init)
                                FormsMainView(rootLetters: RootConjugation(letter1: letters[0], letter2: letters[1], letter3: letters[2]))
                            } label: {
                                HStack { Text(entry.meaning); Spacer(); Text(entry.displayRoot).font(.title2) }
                                    .padding(20).background(.white, in: RoundedRectangle(cornerRadius: 20))
                            }.buttonStyle(.plain)
                        }
                    }.padding(24)
                }.background(Palette.paper).navigationTitle("Saved roots")
            }.tabItem { Label("Saved", systemImage: "bookmark") }
            NavigationStack { CommunityTranslationsView() }.tabItem { Label("Community", systemImage: "person.2") }
            NavigationStack { GuideView() }.tabItem { Label("Field notes", systemImage: "book.closed") }
        }.tint(Palette.green).foregroundStyle(Palette.green)
    }

    private func lookupRoot() {
        let key = RootInput.normalize(rootQuery)
        guard RootInput.isRoot(key) else { searchError = "Enter three Arabic root letters. Spaces and vowel marks are welcome."; return }
        searchError = nil
        openRoot(searchIndex.lookup(key)?.id ?? key)
    }
    private func openRoot(_ key: String) {
        let letters = key.map(String.init)
        guard letters.count == 3 else { return }
        path.append(RootConjugation(letter1: letters[0], letter2: letters[1], letter3: letters[2]))
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View { ContentView() }
}


struct RootCatalogView: View {
    @State private var query = ""
    private var filtered: [RootEntry] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return RootLexicon.entries }
        let root = RootInput.normalize(text)
        return RootLexicon.entries.filter { entry in
            (!root.isEmpty && entry.id.contains(root)) || entry.forms.contains { form in
                form.meaning.localizedCaseInsensitiveContains(text) ||
                (form.metadata ?? []).contains { $0.label.localizedCaseInsensitiveContains(text) }
            }
        }
    }
    var body: some View {
        List(filtered) { entry in
            NavigationLink {
                let letters = entry.id.map(String.init)
                FormsMainView(rootLetters: RootConjugation(letter1: letters[0], letter2: letters[1], letter3: letters[2]))
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    Text(entry.displayRoot).font(.title2)
                    Text(entry.forms.map(\.meaning).joined(separator: "; ")).font(.subheadline)
                    Text("Dictionary drafts · review pending").font(.caption).foregroundStyle(Palette.muted)
                }.padding(.vertical, 8)
            }
        }.navigationTitle("All roots").searchable(text: $query, prompt: "Root, meaning or usage label")
    }
}
