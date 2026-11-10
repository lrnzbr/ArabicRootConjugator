//
//  ArabicRootTranslatorApp.swift
//  ArabicRootTranslator
//
//  Created by Lorenzo Brown on 11/28/22.
//

import SwiftUI

@main
struct ArabicRootTranslatorApp: App {
    var body: some Scene {
        WindowGroup {
            AwzaanRootView()
                .preferredColorScheme(.light)
        }
    }
}

private struct AwzaanRootView: View {
    @AppStorage("hasCompletedOnboardingV1") private var hasCompletedOnboarding = false

    var body: some View {
        ContentView()
            .fullScreenCover(isPresented: Binding(
                get: { !hasCompletedOnboarding },
                set: { isPresented in
                    if !isPresented { hasCompletedOnboarding = true }
                }
            )) {
                OnboardingView {
                    hasCompletedOnboarding = true
                }
                .interactiveDismissDisabled()
            }
    }
}
