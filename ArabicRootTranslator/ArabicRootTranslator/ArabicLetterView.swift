import SwiftUI

enum Palette {
    static let paper = Color(red: 0.97, green: 0.96, blue: 0.93)
    static let green = Color(red: 0.14, green: 0.29, blue: 0.24)
    static let muted = Color(red: 0.43, green: 0.47, blue: 0.42)
    static let sage = Color(red: 0.88, green: 0.91, blue: 0.83)
    static let orange = Color(red: 0.71, green: 0.34, blue: 0.20)
}

struct ArabicLetterView: View {
    @Binding var letter: String
    var position: Int
    var body: some View {
        VStack(spacing: 0) {
            Text("\(position)").font(.caption).foregroundStyle(Palette.muted)
            Picker("Root letter \(position)", selection: $letter) {
                ForEach(RootLexicon.letters, id: \.self) { letter in
                    Text(letter).font(.system(size: 38)).tag(letter)
                }
            }
            .pickerStyle(.wheel)
            .frame(height: 150)
            .clipped()
        }
        .padding(.top, 14)
        .background(.white, in: RoundedRectangle(cornerRadius: 22))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Root letter \(position)\(position == 1 ? ", on the right" : "")")
        .accessibilityValue(letter)
        .accessibilityHint("Swipe up or down to choose an Arabic letter.")
        .accessibilityAdjustableAction { direction in
            guard let index = RootLexicon.letters.firstIndex(of: letter) else { return }
            switch direction {
            case .increment: letter = RootLexicon.letters[min(index + 1, RootLexicon.letters.count - 1)]
            case .decrement: letter = RootLexicon.letters[max(index - 1, 0)]
            @unknown default: break
            }
        }
    }
}

struct Eyebrow: View {
    var text: String
    var body: some View {
        Text(text.uppercased()).font(.system(size: 10, weight: .semibold, design: .monospaced))
            .tracking(2).foregroundStyle(Palette.muted)
    }
}

struct PrimaryButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 16, weight: .semibold))
            .frame(maxWidth: .infinity).padding(19)
            .background(Palette.green.opacity(configuration.isPressed ? 0.8 : 1), in: Capsule())
            .foregroundStyle(.white)
    }
}

struct GuideView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 25) {
                Eyebrow(text: "A small guide")
                Text("A world inside\na word.").font(.system(size: 40, design: .serif))
                Text("Many Arabic words share a family of three root consonants. Changing the pattern can change the meaning.")
                ForEach(Array([("01", "Find the letters", "Select the first root letter on the right. Scroll each wheel to choose the next two."), ("02", "Follow the family", "Explore the available verb forms. Not every root uses every form, and a pattern alone does not prove a word exists."), ("03", "Make it yours", "Read an example and save the root. Hollow, weak, hamzated and doubled roots need their own rules and lexical entries.")].enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 10) {
                        Eyebrow(text: item.0)
                        Text(item.1).font(.title3.bold())
                        Text(item.2).foregroundStyle(Palette.muted)
                    }
                }
                Text("This preliminary edition includes three sample roots. Meanings and original example sentences are seed content awaiting Arabic editorial review. Hans Wehr text has not been imported.")
                    .font(.footnote).foregroundStyle(Palette.muted)
                NavigationLink("Your reports") { FeedbackInboxView() }
                NavigationLink("How Awzaan works") { OnboardingView() }
                NavigationLink("Beta support & privacy") { SupportAndPrivacyView() }
            }.padding(24)
        }.background(Palette.paper).navigationTitle("Field notes")
    }
}
