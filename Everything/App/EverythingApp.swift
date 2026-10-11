import SwiftUI

@main
struct EverythingApp: App {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @StateObject private var coordinator = AppCoordinator.shared
    @StateObject private var performance = PerformanceMonitor()

    init() {
        print("🚀 EverythingApp initializing")
    }

    var body: some Scene {
        let _ = print("🌍 EverythingApp body being built, onboarding=\(hasCompletedOnboarding)")
        return WindowGroup("Everything") {
            Group {
                let _ = print("📺 WindowGroup content building")
                if hasCompletedOnboarding {
                    let _ = print("📺 Main view loading")
                    ZStack {
                        ContentView()
                        HUDOverlay(
                            appState: coordinator.appState,
                            timeController: coordinator.timeController,
                            liveData: coordinator.liveData,
                            settings: coordinator.settings,
                            alerts: coordinator.alerts,
                            performance: performance
                        )
                    }
                } else {
                    let _ = print("📚 Onboarding view loading")
                    OnboardingView()
                        .environmentObject(coordinator.downloader)
                }
            }
            .preferredColorScheme(.dark)
            .onAppear {
                coordinator.startup()
            }
        }
        .defaultSize(width: 1920, height: 1080)
    }
}

extension AppCoordinator {
    func startup() {
        Task {
            await applicationDidLaunch()
        }
    }
}