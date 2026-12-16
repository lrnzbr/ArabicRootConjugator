import SwiftUI
import UIKit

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
    @ScaledMetric(relativeTo: .title) private var letterSize: CGFloat = 38

    private var metrics: ArabicWheelMetrics { ArabicWheelMetrics(pointSize: letterSize) }

    var body: some View {
        VStack(spacing: 0) {
            Text("\(position)").font(.caption).foregroundStyle(Palette.muted)
            ArabicRootWheel(letter: $letter, metrics: metrics)
                .frame(maxWidth: .infinity)
                .frame(height: metrics.rowHeight * 3)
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

// Arabic dots can extend beyond the default SwiftUI wheel row. Size each
// native row from the Arabic font, with breathing room above and below it.
private struct ArabicWheelMetrics {
    var pointSize: CGFloat
    var font: UIFont { UIFont(name: "GeezaPro", size: pointSize) ?? .systemFont(ofSize: pointSize) }
    var rowHeight: CGFloat { ceil(max(64, font.lineHeight + 20)) }
}

private struct ArabicRootWheel: UIViewRepresentable {
    @Binding var letter: String
    var metrics: ArabicWheelMetrics

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> UIPickerView {
        let picker = UIPickerView()
        picker.dataSource = context.coordinator
        picker.delegate = context.coordinator
        picker.clipsToBounds = true
        picker.setContentHuggingPriority(.defaultLow, for: .horizontal)
        picker.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return picker
    }

    func updateUIView(_ picker: UIPickerView, context: Context) {
        context.coordinator.parent = self
        if context.coordinator.renderedPointSize != metrics.pointSize {
            context.coordinator.renderedPointSize = metrics.pointSize
            picker.reloadAllComponents()
        }
        // Root shortcuts, typed lookup and VoiceOver can also change the binding.
        if let row = RootLexicon.letters.firstIndex(of: letter), picker.selectedRow(inComponent: 0) != row {
            picker.selectRow(row, inComponent: 0, animated: false)
        }
    }

    final class Coordinator: NSObject, UIPickerViewDataSource, UIPickerViewDelegate {
        var parent: ArabicRootWheel
        var renderedPointSize: CGFloat?

        init(parent: ArabicRootWheel) { self.parent = parent }

        func numberOfComponents(in pickerView: UIPickerView) -> Int { 1 }

        func pickerView(_ pickerView: UIPickerView, numberOfRowsInComponent component: Int) -> Int {
            RootLexicon.letters.count
        }

        func pickerView(_ pickerView: UIPickerView, rowHeightForComponent component: Int) -> CGFloat {
            parent.metrics.rowHeight
        }

        func pickerView(_ pickerView: UIPickerView, viewForRow row: Int, forComponent component: Int, reusing view: UIView?) -> UIView {
            let label = (view as? UILabel) ?? UILabel()
            label.frame = CGRect(x: 0, y: 0, width: pickerView.bounds.width, height: parent.metrics.rowHeight)
            label.text = RootLexicon.letters[row]
            label.font = parent.metrics.font
            label.textColor = UIColor(Palette.green)
            label.textAlignment = .center
            label.numberOfLines = 1
            label.adjustsFontSizeToFitWidth = true
            label.minimumScaleFactor = 0.5
            label.baselineAdjustment = .alignCenters
            // A row's dots must never be painted over an adjacent letter.
            label.clipsToBounds = true
            return label
        }

        func pickerView(_ pickerView: UIPickerView, didSelectRow row: Int, inComponent component: Int) {
            parent.letter = RootLexicon.letters[row]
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
                Text("This growing edition includes \(RootLexicon.entries.count) roots. Dictionary drafts and original learning examples await Arabic editorial review. PDF-derived meanings identify their source and page. Unrecorded verb forms and examples remain empty.")
                    .font(.footnote).foregroundStyle(Palette.muted)
                NavigationLink("Your reports") { FeedbackInboxView() }
                NavigationLink("How Awzaan works") { OnboardingView() }
                NavigationLink("Beta support & privacy") { SupportAndPrivacyView() }
            }.padding(24)
        }.background(Palette.paper).navigationTitle("Field notes")
    }
}
