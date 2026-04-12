import Foundation
import CoreGraphics
import SwiftUI

@MainActor
class AppState: ObservableObject {
    nonisolated(unsafe) private static var _shared_AppState: AppState = {
        var instance: AppState!
        MainActor.assumeIsolated {
            instance = AppState()
        }
        return instance
    }()
    nonisolated(unsafe) static var shared: AppState { _shared_AppState }
    
    @Published var selectedObjectID: String?
    @Published var selectedObjectName: String?
    @Published var selectedObjectType: String?
    @Published var selectedObjectDescription: String?
    
    @Published var selectedObjectStats: [String: String] = [:]
    @Published var selectedObjectFacts: [String] = []
    @Published var selectedObjectWikipediaURL: URL?
    @Published var selectedObjectLiveData: [String: String] = [:]
    
    @Published var locationPath: [String] = ["Universe", "Milky Way", "Solar System"]
    @Published var currentScaleName: String = ""
    @Published var currentDistanceText: String = ""
    
    @Published var hudVisible: Bool = true
    @Published var showSearch: Bool = false
    @Published var showDatasetManager: Bool = false
    @Published var showSettings: Bool = false
    @Published var showBookmarks: Bool = false
    
    @Published var showRadialMenu: Bool = false
    @Published var radialMenuPosition: CGPoint = .zero
    
    @Published var showBlackHoleCreator: Bool = false
    @Published var showCometCreator: Bool = false
    @Published var showCustomObjectCreator: Bool = false
    
    @Published var isFreeFlyMode: Bool = false
    @Published var showOrbitLines: Bool = true
    @Published var showLabels: Bool = true
    @Published var showConstellations: Bool = false
    
    @Published var spaceWeatherLevel: AlertLevel = .quiet
    @Published var apodEntry: APODEntry?
    @Published var nearEarthObjects: [NearEarthObject] = []
    
    private var hideTimer: Timer?
    
    private init() {}

    func cancelHideTimer() {
        hideTimer?.invalidate()
        hideTimer = nil
    }
    
    func registerInteraction() {
        withAnimation { hudVisible = true }
        scheduleHideHUD()
    }
    
    func scheduleHideHUD() {
        hideTimer?.invalidate()
        hideTimer = Timer.scheduledTimer(withTimeInterval: 8.0, repeats: false) { [weak self] _ in
            Task { @MainActor in
                withAnimation(.easeInOut(duration: 0.4)) {
                    self?.hudVisible = false
                }
            }
        }
    }
    
    func selectObject(id: String, name: String, type: String, stats: [String: String], description: String, facts: [String] = [], liveData: [String: String] = [:], wikipediaURL: URL? = nil) {
        withAnimation(.easeInOut(duration: 0.3)) {
            self.selectedObjectID = id
            self.selectedObjectName = name
            self.selectedObjectType = type
            self.selectedObjectStats = stats
            self.selectedObjectDescription = description
            self.selectedObjectFacts = facts
            self.selectedObjectLiveData = liveData
            self.selectedObjectWikipediaURL = wikipediaURL
        }
        registerInteraction()
    }
    
    func clearSelection() {
        withAnimation(.easeInOut(duration: 0.3)) {
            self.selectedObjectID = nil
            self.selectedObjectName = nil
            self.selectedObjectType = nil
            self.selectedObjectDescription = nil
            self.selectedObjectStats = [:]
            self.selectedObjectFacts = []
            self.selectedObjectLiveData = [:]
            self.selectedObjectWikipediaURL = nil
        }
    }
    
    func updateScale(name: String, distanceMeters: Double) {
        self.currentScaleName = name
        self.currentDistanceText = humanReadable(meters: distanceMeters)
        if distanceMeters < 1.496e11 * 100 {
            self.locationPath = ["Universe", "Milky Way", "Solar System"]
        } else {
            self.locationPath = ["Universe", "Milky Way", "Local Space"]
        }
    }
    
    func humanReadable(meters: Double) -> String {
        if meters < 1000 { return String(format: "%.0f m", meters) }
        if meters < 1e6 { return String(format: "%.1f km", meters / 1000.0) }
        let au = meters / 1.495978707e11
        if au < 10 { return String(format: "%.3f AU", au) }
        let ly = meters / 9.4607304725808e15
        if ly < 1000 { return String(format: "%.2f ly", ly) }
        let kly = ly / 1000.0
        if kly < 1000 { return String(format: "%.2f kly", kly) }
        let pc = meters / 3.085677581e16
        if pc < 1000 { return String(format: "%.2f pc", pc) }
        let kpc = pc / 1000.0
        if kpc < 1000 { return String(format: "%.2f kpc", kpc) }
        return String(format: "%.2f Mpc", kpc / 1000.0)
    }
}
