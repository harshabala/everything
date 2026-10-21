import Foundation
import SwiftUI
import Combine

@MainActor
class AppCoordinator: ObservableObject {
    nonisolated(unsafe) private static var _shared_AppCoordinator: AppCoordinator = {
        var instance: AppCoordinator!
        MainActor.assumeIsolated {
            instance = AppCoordinator()
        }
        return instance
    }()
    nonisolated(unsafe) static var shared: AppCoordinator { _shared_AppCoordinator }
    
    @Published var settings = AppSettings.shared
    @Published var appState = AppState.shared
    @Published var timeController = TimeController.shared
    @Published var registry = DatasetRegistry.shared
    @Published var storage = StorageManager.shared
    @Published var downloader = DatasetDownloader.shared
    @Published var liveData = LiveDataManager()
    @Published var network = NetworkMonitor.shared
    @Published var bookmarks = BookmarkManager.shared
    @Published var alerts = AlertManager.shared
    @Published var solarSystem = SolarSystemCatalog()
    @Published var searchIndex = SearchIndex()
    
    var hygStars: [HYGStar] = []
    var satellites: [TLERecord] = []
    var deepSkyObjects: [NGCObject] = []
    
    private var cancellables = Set<AnyCancellable>()
    
    private init() {
        setupBindings()
        setupDataLoadListeners()
    }
    
    func applicationDidLaunch() async {
        // 1. Create datasets directory
        let datasetsDir = DatasetRegistry.shared.datasetsDirectory()
        try? FileManager.default.createDirectory(at: datasetsDir, withIntermediateDirectories: true)
        
        // 2. Check essential datasets
        let missing = DatasetRegistry.shared.missingEssential()
        if !missing.isEmpty {
            alerts.show(
                title: "Downloading \(missing.count) required dataset(s)",
                message: missing.map(\.name).joined(separator: ", "),
                severity: .info, autoDismiss: 8.0
            )
            for ds in missing {
                downloader.enqueue(datasetID: ds.id)
            }
        }
        
        // 3-5. Load whatever catalogues are already on disk (background); the rest load as they download
        loadDataset(id: "hyg-v3")
        loadDataset(id: "tle-stations")
        loadDataset(id: "opengcn")
        
        // 6. Data load listeners handle search index rebuilding automatically
        // 7. Start storage monitor
        StorageManager.shared.startMonitoring()
        
        // 8. Start live data if online
        if settings.liveDataEnabled && network.isConnected && !settings.offlineMode {
            liveData.startAutoRefresh()
        }
        
        // 9. Auto-download standard if enabled
        if settings.autoDownloadStandard {
            downloader.enqueueAll(priority: .standard)
        }
        
        // 10. Fetch APOD immediately
        Task { [weak self] in
            if let apod = try? await self?.liveData.fetchAPOD() {
                await MainActor.run { AppState.shared.apodEntry = apod }
            }
        }
        
        // 11. Fetch NEOs
        Task { [weak self] in
            if let neos = try? await self?.liveData.fetchNearEarthObjects() {
                await MainActor.run { AppState.shared.nearEarthObjects = neos }
            }
        }
        
        // 12. Start time controller
        TimeController.shared.start()
        
        // 13. Post app ready
        EventSystem.post(.appReady)
    }
    
    /// Parses a downloaded catalogue off the main thread and posts the matching "loaded" event.
    func loadDataset(id: String) {
        let registry = DatasetRegistry.shared
        switch id {
        case "hyg-v3":
            guard let url = registry.localURL(for: id) else { return }
            Task.detached(priority: .background) {
                let stars = (try? HYGParser().parse(csvURL: url)) ?? []
                await MainActor.run {
                    AppCoordinator.shared.hygStars = stars
                    EventSystem.post(.hygStarsLoaded)
                }
            }
        case "tle-stations", "tle-active":
            let tleURLs = ["tle-stations", "tle-active"].compactMap { registry.localURL(for: $0) }
            guard !tleURLs.isEmpty else { return }
            Task.detached(priority: .background) {
                var allTLEs: [TLERecord] = []
                for url in tleURLs {
                    guard let str = try? String(contentsOf: url, encoding: .utf8) else { continue }
                    let parsed = (try? TLEParser().parse(tleString: str)) ?? []
                    allTLEs.append(contentsOf: parsed)
                }
                var seen = Set<Int>()
                let unique = allTLEs.filter { seen.insert($0.noradID).inserted }
                await MainActor.run {
                    AppCoordinator.shared.satellites = unique
                    EventSystem.post(.tlesLoaded)
                }
            }
        case "opengcn":
            guard let url = registry.localURL(for: id) else { return }
            Task.detached(priority: .background) {
                let objects = (try? NGCParser().parse(csvURL: url)) ?? []
                await MainActor.run {
                    AppCoordinator.shared.deepSkyObjects = objects
                    EventSystem.post(.ngcLoaded)
                }
            }
        default:
            break
        }
    }
    
    private func setupDataLoadListeners() {
        NotificationCenter.default.addObserver(forName: .hygStarsLoaded, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.rebuildSearchIndex() }
        }
        NotificationCenter.default.addObserver(forName: .tlesLoaded, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.rebuildSearchIndex() }
        }
        NotificationCenter.default.addObserver(forName: .ngcLoaded, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.rebuildSearchIndex() }
        }
    }
    
    private func rebuildSearchIndex() {
        searchIndex.build(
            stars: hygStars,
            bodies: Array(solarSystem.catalog.values),
            satellites: satellites,
            deepSky: deepSkyObjects
        )
    }
    
    private func setupBindings() {
        timeController.$currentDate
            .throttle(for: .milliseconds(16), scheduler: RunLoop.main, latest: true)
            .sink { [weak self] date in
                EventSystem.post(.timeChanged, userInfo: ["date": date, "jd": self?.timeController.julianDate ?? 0])
            }
            .store(in: &cancellables)
            
        liveData.$spaceWeather
            .compactMap { $0?.alertLevel }
            .receive(on: RunLoop.main)
            .sink { [weak self] level in
                self?.appState.spaceWeatherLevel = level
            }
            .store(in: &cancellables)
            
        liveData.$apod
            .receive(on: RunLoop.main)
            .sink { [weak self] entry in
                self?.appState.apodEntry = entry
            }
            .store(in: &cancellables)
            
        network.$isConnected
            .receive(on: RunLoop.main)
            .sink { [weak self] connected in
                guard let self = self else { return }
                if connected && self.settings.liveDataEnabled {
                    self.liveData.startAutoRefresh()
                } else {
                    self.liveData.stopAutoRefresh()
                }
            }
            .store(in: &cancellables)
            
        NotificationCenter.default.publisher(for: .storageEvicted)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.alerts.show(title: "Dataset Evicted", message: "A dataset was deleted to free up disk space.", severity: .warning, autoDismiss: 5.0)
            }
            .store(in: &cancellables)
            
        NotificationCenter.default.publisher(for: .datasetDownloaded)
            .receive(on: RunLoop.main)
            .sink { [weak self] notification in
                let id = notification.userInfo?["id"] as? String ?? "Dataset"
                let name = DatasetRegistry.shared.datasets[id]?.name ?? id
                self?.alerts.show(title: "Download Complete", message: "\(name) is ready.", severity: .info, autoDismiss: 5.0)
                self?.loadDataset(id: id)
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Radial Menu
    
    enum RadialAction {
        case injectBlackHole, injectComet, injectCustom
        case toggleLabels, toggleOrbits, toggleConstellations
        case screenshot, settings
    }
    
    func handleRadialAction(_ action: RadialAction) {
        switch action {
        case .injectBlackHole:
            appState.showBlackHoleCreator = true
        case .injectComet:
            appState.showCometCreator = true
        case .injectCustom:
            appState.showCustomObjectCreator = true
        case .toggleLabels:
            appState.showLabels.toggle()
            EventSystem.post(.settingsChanged)
        case .toggleOrbits:
            appState.showOrbitLines.toggle()
            EventSystem.post(.settingsChanged)
        case .toggleConstellations:
            appState.showConstellations.toggle()
            EventSystem.post(.settingsChanged)
        case .screenshot:
            EventSystem.post(.screenshotRequested)
        case .settings:
            appState.showSettings = true
        }
    }
}
