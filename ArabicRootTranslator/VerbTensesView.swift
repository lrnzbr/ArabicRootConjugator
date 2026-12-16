import SwiftUI

struct VerbTensesView: View {
    var entry: RootEntry
    var form: LexicalForm
    @State private var vote = 0
    @State private var showConjugation = false
    @State private var conjugationSection = "perfect"
    @State private var reportContext: FeedbackContext?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 25) {
                Eyebrow(text: "\(entry.displayRoot) / Form \(form.roman)")
                Text(form.arabic).font(.system(size: 66)).frame(maxWidth: .infinity).padding(.top, 15)
                Text(form.transliteration.isEmpty ? "Transliteration not recorded" : form.transliteration).font(.subheadline.monospaced()).foregroundStyle(Palette.muted).frame(maxWidth: .infinity)
                Text(form.meaning).font(.system(size: 38, design: .serif))
                Button { reportContext = .meaning(entry: entry, form: form) } label: { Label("Report this meaning", systemImage: "flag") }.font(.footnote)
                if let metadata = form.metadata, !metadata.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(metadata) { badge in
                            Label(badge.label + (badge.reviewStatus == .needsReview ? " · draft" : ""), systemImage: "tag")
                                .font(.caption).padding(8).background(Palette.sage, in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
                NavigationLink("Suggest another translation") { TranslationSuggestionView(root: entry.id, lemma: form.arabic) }
                Text(form.note).foregroundStyle(Palette.muted).lineSpacing(4)
                Eyebrow(text: "Three ways to use it")
                VStack(spacing: 0) {
                    tense("Past · he", arabic: form.arabic, features: .pastHe)
                    Divider()
                    tense("Present · he", arabic: form.present, features: .presentHe)
                    Divider()
                    tense("Imperative · you (m. sg.)", arabic: form.imperative, features: .imperativeYou)
                }.padding(20).background(.white, in: RoundedRectangle(cornerRadius: 22))
                conjugation
                VStack(alignment: .leading, spacing: 18) {
                    Eyebrow(text: "In a sentence")
                    if let example = form.example, let translation = form.translation {
                    Text(example).font(.system(size: 29)).multilineTextAlignment(.trailing).frame(maxWidth: .infinity, alignment: .trailing)
                    Text(translation).font(.body)
                    } else {
                        Text("An example has not been recorded yet.").font(.body)
                    }
                    if form.example != nil { Text("Original learning example · review pending").font(.caption).foregroundStyle(Palette.muted) }
                }.padding(23).background(Palette.sage.opacity(0.55), in: RoundedRectangle(cornerRadius: 22))
                if let source = form.source, let url = URL(string: source), ["https", "http"].contains(url.scheme ?? "") {
                    Link("Entry reference ↗", destination: url).font(.caption)
                }
                NavigationLink("Your reports") { FeedbackInboxView() }.font(.footnote)
                VStack(alignment: .leading, spacing: 14) {
                    Text("Does this translation help?").font(.headline)
                    HStack(spacing: 15) {
                        voteButton("Helpful", icon: "hand.thumbsup", value: 1)
                        voteButton("Needs work", icon: "hand.thumbsdown", value: -1)
                    }
                    Text(vote == 0 ? "Voting preview · stored in this view only. Community voting comes later." : "Feedback selected for this preview. Nothing has been submitted online.")
                        .font(.caption).foregroundStyle(Palette.muted)
                }
            }.padding(24)
        }.background(Palette.paper)
            .navigationTitle("Form \(form.roman)").navigationBarTitleDisplayMode(.inline)
            .toolbar(.visible, for: .navigationBar)
            .id(form.id)
            .sheet(item: $reportContext) { FeedbackReportView(context: $0) }
    }

    private func tense(_ label: String, arabic: String?, features: InflectionFeatures) -> some View {
        HStack { Text(label).font(.subheadline); Spacer(); if let arabic { Text(arabic).font(.system(size: 28)) } else { Text("Not yet recorded").font(.caption).foregroundStyle(Palette.muted) }
            Button { reportContext = .inflection(entry: entry, form: form, features: features, text: arabic) } label: { Image(systemName: "flag") }
                .accessibilityLabel("Report \(label)").frame(minWidth: 36, minHeight: 44)
        }.padding(.vertical, 12)
    }

    @ViewBuilder private var conjugation: some View {
        if let sections = form.conjugation, !sections.isEmpty {
            DisclosureGroup("Explore conjugation", isExpanded: $showConjugation) {
                VStack(alignment: .leading, spacing: 16) {
                    Text(form.conjugationNote ?? "Generated forms await Arabic review.")
                        .font(.footnote).foregroundStyle(Palette.muted)
                    Picker("Tense or mood", selection: $conjugationSection) {
                        ForEach(sections) { section in Text(section.title).tag(section.id) }
                    }.pickerStyle(.menu)
                    if let section = sections.first(where: { $0.id == conjugationSection }) {
                        ForEach(section.rows) { row in
                            HStack(alignment: .top, spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(row.pronoun).font(.system(size: 23))
                                    Text(row.label).font(.caption).foregroundStyle(Palette.muted)
                                }
                                Spacer(minLength: 4)
                                VStack(alignment: .trailing, spacing: 4) {
                                    if row.variants.isEmpty {
                                        Text(row.status == .notApplicable ? "Not applicable" : "Not yet recorded").font(.caption)
                                    } else {
                                        Text(row.variants.map(\.text).joined(separator: " / "))
                                            .font(.system(size: 28))
                                    }
                                    Text(row.status == .available ? row.originLabel : row.reason ?? "No form recorded.")
                                        .font(.caption2).foregroundStyle(Palette.muted)
                                }.multilineTextAlignment(.trailing)
                                Button { reportContext = .inflection(entry: entry, form: form, section: section, row: row) } label: { Image(systemName: "flag") }
                                    .accessibilityLabel("Report \(section.title), \(row.label)").frame(minWidth: 36, minHeight: 44)
                            }.padding(.vertical, 7)
                            Divider()
                        }
                    }
                    Text("Active voice · dual ‘you’ forms are shared by both genders. Generated patterns do not establish a new dictionary meaning.")
                        .font(.caption).foregroundStyle(Palette.muted)
                }.padding(.top, 16)
            }.padding(20).background(.white, in: RoundedRectangle(cornerRadius: 22))
        } else if let note = form.conjugationNote {
            Text(note).font(.footnote).foregroundStyle(Palette.muted)
        }
    }

    private func voteButton(_ title: String, icon: String, value: Int) -> some View {
        Button { vote = vote == value ? 0 : value } label: {
            Label(title, systemImage: icon + (vote == value ? ".fill" : ""))
                .font(.caption).padding(13)
                .background(vote == value ? Palette.sage : .white, in: Capsule())
        }.buttonStyle(.plain).accessibilityAddTraits(vote == value ? .isSelected : [])
    }
}
