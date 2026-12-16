import SwiftUI

struct OnboardingView: View {
    @Environment(\.dismiss) private var dismiss
    var onComplete: (() -> Void)?

    init(onComplete: (() -> Void)? = nil) {
        self.onComplete = onComplete
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Spacer(minLength: 18)
                HStack {
                    Label("awzaan", systemImage: "leaf")
                        .font(.system(size: 25, weight: .semibold, design: .serif))
                    Spacer()
                    Text("أوزان").font(.title2)
                }
                Eyebrow(text: "A learner beta")
                Text("Find the family\ninside a word.")
                    .font(.system(size: 42, design: .serif))
                    .tracking(-1.2)
                Text("Awzaan helps you explore Arabic words through their three-letter roots. Start with letters you know, or type a root directly.")
                    .foregroundStyle(Palette.muted)
                    .lineSpacing(4)

                OnboardingCard(
                    number: "01",
                    title: "Explore a root",
                    detail: "Choose the first root letter on the right, then follow the family into meanings and verb forms."
                )
                OnboardingCard(
                    number: "02",
                    title: "Treat patterns as clues",
                    detail: "A generated pattern is not proof that a word or meaning is attested. Awzaan marks missing and unreviewed material honestly."
                )
                OnboardingCard(
                    number: "03",
                    title: "Help the dictionary grow",
                    detail: "Flag an inconsistency from a meaning or conjugation. Your report is saved before it is sent and never changes an entry automatically."
                )

                Text("Core browsing and saved roots work on-device. A connection is used for Community meanings, review submissions and the expert portal.")
                    .font(.footnote)
                    .foregroundStyle(Palette.muted)
            }
            .padding(24)
        }
        .background(Palette.paper)
        .safeAreaInset(edge: .bottom) {
            Button(onComplete == nil ? "Done" : "Start exploring") {
                onComplete?()
                dismiss()
            }
            .buttonStyle(PrimaryButton())
            .padding(24)
            .background(.ultraThinMaterial)
        }
        .navigationTitle("Welcome")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct OnboardingCard: View {
    let number: String
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: number)
            Text(title).font(.title3.bold())
            Text(detail).foregroundStyle(Palette.muted)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 20))
    }
}

struct SupportAndPrivacyView: View {
    private var version: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        return "Version \(short) (\(build))"
    }

    var body: some View {
        List {
            Section("Beta support") {
                Text("If a meaning or conjugation looks wrong, use its flag button. You can review saved and sent reports under Field notes → Your reports.")
                Link("Email support · lorenzo@vydr.io", destination: URL(string: "mailto:lorenzo@vydr.io?subject=Awzaan%20beta%20support")!)
                Text("Use this address for navigation, installation, access, privacy, or report-deletion requests.")
            }

            Section("What stays on this device") {
                Label("Saved roots and the onboarding choice", systemImage: "iphone")
                Label("Reports and translation suggestions that have not been sent", systemImage: "tray")
                Text("The core dictionary is bundled with the app and does not require an account or analytics service.")
                    .font(.footnote)
                    .foregroundStyle(Palette.muted)
            }

            Section("What is sent when you report an issue") {
                Text("Awzaan creates an anonymous Supabase identifier and sends your report text, optional correction, the exact root or conjugation cell, app data version, and delivery metadata needed to prevent duplicate submissions.")
                Text("No name, email address, advertising identifier, contacts, location, or analytics events are requested. Reports are used only for beta support and editorial review; they are not advertising data and are not sold.")
            }

            Section("Community and expert applications") {
                Text("Translation suggestions include your root, word, proposed meaning and source details. They are saved on this device before sending and remain pending until a trusted expert approves them. Approved translations and their source details are public.")
                Text("Expert registration in the portal asks for an email address, name and qualifications. Your application is visible to you and administrators; applying does not grant review access.")
                NavigationLink("Your translation suggestions") { TranslationInboxView() }
            }

            Section("Control and limits") {
                Text("A report remains editable only before it is submitted. This beta does not provide account recovery or in-app deletion of a submitted report because it uses an installation-scoped anonymous identity. Email lorenzo@vydr.io to request removal of a submitted report.")
                NavigationLink("View your reports") { FeedbackInboxView() }
            }

            Section {
                Text(version)
                    .foregroundStyle(Palette.muted)
            }
        }
        .navigationTitle("Support & privacy")
    }
}
