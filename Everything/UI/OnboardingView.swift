import SwiftUI

struct OnboardingView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @EnvironmentObject var downloader: DatasetDownloader
    @State private var currentPage = 0
    
    var body: some View {
        ZStack {
            LinearGradient(colors: [.black, Color(red: 0.05, green: 0.1, blue: 0.2)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            
            VStack {
                HStack {
                    Spacer()
                    Button("Skip") { hasCompletedOnboarding = true }
                        .foregroundColor(.secondary)
                        .padding()
                }
                
                Spacer()
                
                ZStack {
                    switch currentPage {
                    case 0:
                        onboardPage(icon: "sparkles", title: "Welcome to Everything", subtitle: "A hyper-realistic, fully simulated universe running locally on your Mac.")
                    case 1:
                        onboardPage(icon: "globe.americas", title: "Explore Boundless Space", subtitle: "Seamlessly fly from the surface of Earth to the edges of the observable universe.")
                    case 2:
                        onboardPage(icon: "magnifyingglass", title: "Discover Real Data", subtitle: "Integrated with NASA APIs and Celestrak. Everything you see is based on actual astronomical catalogs.")
                    case 3:
                        onboardPage(icon: "aqi.high", title: "N-Body Physics & Injection", subtitle: "Simulate gravity with precision. Summon black holes or comets and watch the cosmos react.")
                    case 4:
                        VStack(spacing: 20) {
                            Image(systemName: "icloud.and.arrow.down")
                                .font(.system(size: 60))
                                .foregroundColor(.blue)
                            Text("Download Datasets")
                                .font(.largeTitle.bold())
                            Text("To see the universe in its full glory, you need high-resolution textures and deep sky catalogs.")
                                .font(.title3)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 40)
                            
                            DatasetQuickDownload()
                                .environmentObject(downloader)
                                .padding()
                        }
                    case 5:
                        onboardPage(icon: "checkmark.circle.fill", title: "You're Ready", subtitle: "The universe is yours.")
                    default: EmptyView()
                    }
                }
                
                HStack(spacing: 8) {
                    ForEach(0..<6) { i in
                        Circle()
                            .fill(currentPage == i ? Color.white : Color.white.opacity(0.3))
                            .frame(width: 8, height: 8)
                    }
                }
                .padding()
                
                Button(currentPage == 5 ? "Start Exploring" : "Next") {
                    if currentPage == 5 {
                        hasCompletedOnboarding = true
                    } else {
                        withAnimation { currentPage += 1 }
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.bottom, 40)
            }
        }
    }
    
    private func onboardPage(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 20) {
            Image(systemName: icon)
                .font(.system(size: 60))
                .foregroundColor(.blue)
            Text(title)
                .font(.largeTitle.bold())
            Text(subtitle)
                .font(.title3)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
    }
}

struct DatasetQuickDownload: View {
    @EnvironmentObject var downloader: DatasetDownloader
    @State private var isDownloading = false
    
    var body: some View {
        VStack {
            Button("Download Standard Datasets") {
                downloader.enqueueAll(priority: .standard)
                isDownloading = true
            }
            .buttonStyle(.bordered)
            .disabled(isDownloading)
            
            Text("~150 MB total")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}
