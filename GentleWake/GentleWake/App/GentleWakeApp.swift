import SwiftUI

@main
struct GentleWakeApp: App {
    @State private var store = WakeStore.shared
    @State private var router = AppRouter.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(router)
                .preferredColorScheme(.dark)
                .tint(Theme.amber)
                .foregroundStyle(Theme.cream)
        }
    }
}

/// Switches between the three moods of the app: planning (home),
/// sleeping (nightstand) and waking up (morning).
struct RootView: View {
    @Environment(AppRouter.self) private var router
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            switch router.screen {
            case .home:
                HomeView()
                    .transition(.opacity)
            case .nightstand:
                NightstandView()
                    .transition(.opacity)
            case .morning:
                MorningView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.8), value: router.screen)
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { router.consumePendingMorning() }
        }
    }
}
