import SwiftUI

@main
struct EverythingApp: App {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @StateObject private var coordinator = AppCoordinator.shared
    @StateObject private var performance = PerformanceMonitor()

    var body: some Scene {
        WindowGroup("Everything") {
            Group {
                if hasCompletedOnboarding {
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