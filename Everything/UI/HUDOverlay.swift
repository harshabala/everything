import SwiftUI

struct HUDOverlay: View {
    @ObservedObject var appState: AppState
    @ObservedObject var timeController: TimeController
    @ObservedObject var liveData: LiveDataManager
    @ObservedObject var settings: AppSettings
    @ObservedObject var alerts: AlertManager
    @ObservedObject var performance: PerformanceMonitor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var hudFadeAnimation: Animation {
        reduceMotion ? .linear(duration: 0.05) : .easeInOut(duration: 0.4)
    }

    private var searchToggleAnimation: Animation {
        reduceMotion ? .linear(duration: 0.05) : .spring(response: 0.3, dampingFraction: 0.7)
    }

    var body: some View {
        ZStack {
            VStack {
                HStack(alignment: .top) {
                    LocationBreadcrumb(path: appState.locationPath)
                    
                    Spacer()
                    
                    HStack(spacing: 12) {
                        if settings.liveDataEnabled {
                            SpaceWeatherIndicator(level: appState.spaceWeatherLevel)
                        }
                        
                        Button {
                            withAnimation(searchToggleAnimation) { appState.showSearch.toggle() }
                        } label: {
                            Image(systemName: "magnifyingglass")
                                .padding(8)
                                .background(.ultraThinMaterial, in: Circle())
                                .foregroundColor(.white)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Search")
                        .help("Search")
                    }
                }
                .padding()
                
                if appState.showSearch {
                    SearchBar()
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .environmentObject(appState)
                }
                
                Spacer()
                
                TimelineBar()
                    .environmentObject(timeController)
                    .padding(.bottom, 20)
            }
            
            AlertBannerStack(alertManager: alerts)
            
            if let _ = appState.selectedObjectName {
                HStack {
                    Spacer()
                    ObjectInspector()
                        .environmentObject(appState)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            
            if appState.showDatasetManager {
                HStack {
                    DatasetManagerView()
                        .transition(.move(edge: .leading).combined(with: .opacity))
                    Spacer()
                }
            }
            
            if appState.showRadialMenu {
                RadialMenu(position: appState.radialMenuPosition)
                    .environmentObject(appState)
                    .position(appState.radialMenuPosition)
                    .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .center)))
            }
            
            if settings.fpsCounterEnabled {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        PerformanceOverlay(monitor: performance)
                            .padding(.bottom, 80)
                            .padding(.trailing, 20)
                    }
                }
            }
        }
        .opacity(appState.hudVisible ? 1 : 0)
        .animation(hudFadeAnimation, value: appState.hudVisible)
        .onHover { hovering in
            if hovering {
                appState.cancelHideTimer()
            }
        }
    }
}
