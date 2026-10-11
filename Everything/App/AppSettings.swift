import Foundation

enum QualityPreset: String, Codable { case low, medium, high, ultra }
enum TonemappingMode: String, Codable { case aces, reinhard, filmic, linear }
enum StarLabelMode: String, Codable { case none, namedOnly, all }

@MainActor
class AppSettings: ObservableObject, Codable {
    nonisolated(unsafe) private static var _shared: AppSettings = {
        if let stored = UserDefaults.standard.data(forKey: "appSettings"),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: stored) {
            return decoded
        }
        var instance: AppSettings!
        MainActor.assumeIsolated {
            instance = AppSettings()
        }
        return instance
    }()
    nonisolated(unsafe) static var shared: AppSettings { _shared }
    
    @Published var qualityPreset: QualityPreset = .high { didSet { save() } }
    @Published var resolutionScale: Float = 1.0 { didSet { save() } }
    @Published var msaaSamples: Int = 4 { didSet { save() } }
    @Published var vsyncEnabled: Bool = true { didSet { save() } }
    
    @Published var bloomEnabled: Bool = true { didSet { save() } }
    @Published var bloomIntensity: Float = 0.6 { didSet { save() } }
    @Published var bloomTightRadius: Float = 4.0 { didSet { save() } }
    @Published var bloomWideRadius: Float = 20.0 { didSet { save() } }
    @Published var bloomUltraRadius: Float = 80.0 { didSet { save() } }
    @Published var anamorphicEnabled: Bool = true { didSet { save() } }
    @Published var anamorphicIntensity: Float = 0.3 { didSet { save() } }
    @Published var lensFlareEnabled: Bool = true { didSet { save() } }
    @Published var filmGrainEnabled: Bool = false { didSet { save() } }
    @Published var filmGrainIntensity: Float = 0.02 { didSet { save() } }
    @Published var chromaticAberrationEnabled: Bool = false { didSet { save() } }
    @Published var chromaticAberrationIntensity: Float = 0.005 { didSet { save() } }
    @Published var tonemappingMode: TonemappingMode = .aces { didSet { save() } }
    @Published var starTwinkleEnabled: Bool = true { didSet { save() } }
    @Published var starTwinkleSpeed: Float = 1.0 { didSet { save() } }
    @Published var atmosphereEnabled: Bool = true { didSet { save() } }
    @Published var coronaEnabled: Bool = true { didSet { save() } }
    @Published var granulationEnabled: Bool = true { didSet { save() } }
    @Published var prominencesEnabled: Bool = true { didSet { save() } }
    
    @Published var fieldOfView: Float = 60.0 { didSet { save() } }
    @Published var mouseSensitivity: Float = 1.0 { didSet { save() } }
    @Published var scrollSensitivity: Float = 1.0 { didSet { save() } }
    @Published var invertMouseY: Bool = false { didSet { save() } }
    @Published var smoothCamera: Bool = true { didSet { save() } }
    @Published var cameraSmoothing: Float = 0.1 { didSet { save() } }
    
    @Published var starLabelMode: StarLabelMode = .namedOnly { didSet { save() } }
    @Published var planetLabels: Bool = true { didSet { save() } }
    @Published var moonLabels: Bool = false { didSet { save() } }
    @Published var satelliteLabels: Bool = false { didSet { save() } }
    @Published var deepSkyLabels: Bool = false { didSet { save() } }
    @Published var constellationLines: Bool = false { didSet { save() } }
    @Published var orbitLines: Bool = true { didSet { save() } }
    @Published var orbitLineOpacity: Double = 0.4 { didSet { save() } }
    @Published var eclipticEnabled: Bool = false { didSet { save() } }
    @Published var gridEnabled: Bool = false { didSet { save() } }
    @Published var scaleBarEnabled: Bool = true { didSet { save() } }
    @Published var fpsCounterEnabled: Bool = false { didSet { save() } }
    
    @Published var maxDiskBudget: Int64 = 25_000_000_000 { didSet { save() } }
    @Published var autoDownloadStandard: Bool = true { didSet { save() } }
    @Published var liveDataEnabled: Bool = true { didSet { save() } }
    @Published var solarUpdateInterval: Double = 720.0 { didSet { save() } }
    @Published var tleUpdateInterval: Double = 86400.0 { didSet { save() } }
    @Published var offlineMode: Bool = false { didSet { save() } }
    @Published var nasaAPIKey: String = "DEMO_KEY" { didSet { save() } }
    
    @Published var defaultTimeScale: Double = 1.0 { didSet { save() } }
    @Published var nBodyEnabled: Bool = false { didSet { save() } }
    @Published var showTrails: Bool = true { didSet { save() } }
    @Published var trailLength: Int = 200 { didSet { save() } }
    
    enum CodingKeys: String, CodingKey {
        case qualityPreset, resolutionScale, msaaSamples, vsyncEnabled
        case bloomEnabled, bloomIntensity, bloomTightRadius, bloomWideRadius, bloomUltraRadius
        case anamorphicEnabled, anamorphicIntensity, lensFlareEnabled, filmGrainEnabled, filmGrainIntensity
        case chromaticAberrationEnabled, chromaticAberrationIntensity, tonemappingMode
        case starTwinkleEnabled, starTwinkleSpeed, atmosphereEnabled, coronaEnabled, granulationEnabled, prominencesEnabled
        case fieldOfView, mouseSensitivity, scrollSensitivity, invertMouseY, smoothCamera, cameraSmoothing
        case starLabelMode, planetLabels, moonLabels, satelliteLabels, deepSkyLabels, constellationLines
        case orbitLines, orbitLineOpacity, eclipticEnabled, gridEnabled, scaleBarEnabled, fpsCounterEnabled
        case maxDiskBudget, autoDownloadStandard, liveDataEnabled, solarUpdateInterval, tleUpdateInterval
        case offlineMode, nasaAPIKey, defaultTimeScale, nBodyEnabled, showTrails, trailLength
    }
    
    private init() {}
    
    required nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        _qualityPreset = Published(wrappedValue: try c.decodeIfPresent(QualityPreset.self, forKey: .qualityPreset) ?? .high)
        _resolutionScale = Published(wrappedValue: try c.decodeIfPresent(Float.self, forKey: .resolutionScale) ?? 1.0)
        _msaaSamples = Published(wrappedValue: try c.decodeIfPresent(Int.self, forKey: .msaaSamples) ?? 4)
        _vsyncEnabled = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .vsyncEnabled) ?? true)
        
        _bloomEnabled = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .bloomEnabled) ?? true)
        _bloomIntensity = Published(wrappedValue: try c.decodeIfPresent(Float.self, forKey: .bloomIntensity) ?? 0.6)
        _bloomTightRadius = Published(wrappedValue: try c.decodeIfPresent(Float.self, forKey: .bloomTightRadius) ?? 4.0)
        _bloomWideRadius = Published(wrappedValue: try c.decodeIfPresent(Float.self, forKey: .bloomWideRadius) ?? 20.0)
        _bloomUltraRadius = Published(wrappedValue: try c.decodeIfPresent(Float.self, forKey: .bloomUltraRadius) ?? 80.0)
        _anamorphicEnabled = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .anamorphicEnabled) ?? true)
        _anamorphicIntensity = Published(wrappedValue: try c.decodeIfPresent(Float.self, forKey: .anamorphicIntensity) ?? 0.3)
        _lensFlareEnabled = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .lensFlareEnabled) ?? true)
        _filmGrainEnabled = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .filmGrainEnabled) ?? false)
        _filmGrainIntensity = Published(wrappedValue: try c.decodeIfPresent(Float.self, forKey: .filmGrainIntensity) ?? 0.02)
        _chromaticAberrationEnabled = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .chromaticAberrationEnabled) ?? false)
        _chromaticAberrationIntensity = Published(wrappedValue: try c.decodeIfPresent(Float.self, forKey: .chromaticAberrationIntensity) ?? 0.005)
        _tonemappingMode = Published(wrappedValue: try c.decodeIfPresent(TonemappingMode.self, forKey: .tonemappingMode) ?? .aces)
        
        _starTwinkleEnabled = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .starTwinkleEnabled) ?? true)
        _starTwinkleSpeed = Published(wrappedValue: try c.decodeIfPresent(Float.self, forKey: .starTwinkleSpeed) ?? 1.0)
        _atmosphereEnabled = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .atmosphereEnabled) ?? true)
        _coronaEnabled = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .coronaEnabled) ?? true)
        _granulationEnabled = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .granulationEnabled) ?? true)
        _prominencesEnabled = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .prominencesEnabled) ?? true)
        
        _fieldOfView = Published(wrappedValue: try c.decodeIfPresent(Float.self, forKey: .fieldOfView) ?? 60.0)
        _mouseSensitivity = Published(wrappedValue: try c.decodeIfPresent(Float.self, forKey: .mouseSensitivity) ?? 1.0)
        _scrollSensitivity = Published(wrappedValue: try c.decodeIfPresent(Float.self, forKey: .scrollSensitivity) ?? 1.0)
        _invertMouseY = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .invertMouseY) ?? false)
        _smoothCamera = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .smoothCamera) ?? true)
        _cameraSmoothing = Published(wrappedValue: try c.decodeIfPresent(Float.self, forKey: .cameraSmoothing) ?? 0.1)
        
        _starLabelMode = Published(wrappedValue: try c.decodeIfPresent(StarLabelMode.self, forKey: .starLabelMode) ?? .namedOnly)
        _planetLabels = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .planetLabels) ?? true)
        _moonLabels = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .moonLabels) ?? false)
        _satelliteLabels = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .satelliteLabels) ?? false)
        _deepSkyLabels = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .deepSkyLabels) ?? false)
        _constellationLines = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .constellationLines) ?? false)
        _orbitLines = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .orbitLines) ?? true)
        _orbitLineOpacity = Published(wrappedValue: try c.decodeIfPresent(Double.self, forKey: .orbitLineOpacity) ?? 0.4)
        _eclipticEnabled = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .eclipticEnabled) ?? false)
        _gridEnabled = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .gridEnabled) ?? false)
        _scaleBarEnabled = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .scaleBarEnabled) ?? true)
        _fpsCounterEnabled = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .fpsCounterEnabled) ?? false)
        
        _maxDiskBudget = Published(wrappedValue: try c.decodeIfPresent(Int64.self, forKey: .maxDiskBudget) ?? 25_000_000_000)
        _autoDownloadStandard = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .autoDownloadStandard) ?? true)
        _liveDataEnabled = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .liveDataEnabled) ?? true)
        _solarUpdateInterval = Published(wrappedValue: try c.decodeIfPresent(Double.self, forKey: .solarUpdateInterval) ?? 720.0)
        _tleUpdateInterval = Published(wrappedValue: try c.decodeIfPresent(Double.self, forKey: .tleUpdateInterval) ?? 86400.0)
        _offlineMode = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .offlineMode) ?? false)
        _nasaAPIKey = Published(wrappedValue: try c.decodeIfPresent(String.self, forKey: .nasaAPIKey) ?? "DEMO_KEY")
        
        _defaultTimeScale = Published(wrappedValue: try c.decodeIfPresent(Double.self, forKey: .defaultTimeScale) ?? 1.0)
        _nBodyEnabled = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .nBodyEnabled) ?? false)
        _showTrails = Published(wrappedValue: try c.decodeIfPresent(Bool.self, forKey: .showTrails) ?? true)
        _trailLength = Published(wrappedValue: try c.decodeIfPresent(Int.self, forKey: .trailLength) ?? 200)
    }
    
    nonisolated func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try MainActor.assumeIsolated {
            try c.encode(self.qualityPreset, forKey: .qualityPreset)
            try c.encode(self.resolutionScale, forKey: .resolutionScale)
            try c.encode(self.msaaSamples, forKey: .msaaSamples)
            try c.encode(self.vsyncEnabled, forKey: .vsyncEnabled)
            try c.encode(self.bloomEnabled, forKey: .bloomEnabled)
            try c.encode(self.bloomIntensity, forKey: .bloomIntensity)
            try c.encode(self.bloomTightRadius, forKey: .bloomTightRadius)
            try c.encode(self.bloomWideRadius, forKey: .bloomWideRadius)
            try c.encode(self.bloomUltraRadius, forKey: .bloomUltraRadius)
            try c.encode(self.anamorphicEnabled, forKey: .anamorphicEnabled)
            try c.encode(self.anamorphicIntensity, forKey: .anamorphicIntensity)
            try c.encode(self.lensFlareEnabled, forKey: .lensFlareEnabled)
            try c.encode(self.filmGrainEnabled, forKey: .filmGrainEnabled)
            try c.encode(self.filmGrainIntensity, forKey: .filmGrainIntensity)
            try c.encode(self.chromaticAberrationEnabled, forKey: .chromaticAberrationEnabled)
            try c.encode(self.chromaticAberrationIntensity, forKey: .chromaticAberrationIntensity)
            try c.encode(self.tonemappingMode, forKey: .tonemappingMode)
            try c.encode(self.starTwinkleEnabled, forKey: .starTwinkleEnabled)
            try c.encode(self.starTwinkleSpeed, forKey: .starTwinkleSpeed)
            try c.encode(self.atmosphereEnabled, forKey: .atmosphereEnabled)
            try c.encode(self.coronaEnabled, forKey: .coronaEnabled)
            try c.encode(self.granulationEnabled, forKey: .granulationEnabled)
            try c.encode(self.prominencesEnabled, forKey: .prominencesEnabled)
            try c.encode(self.fieldOfView, forKey: .fieldOfView)
            try c.encode(self.mouseSensitivity, forKey: .mouseSensitivity)
            try c.encode(self.scrollSensitivity, forKey: .scrollSensitivity)
            try c.encode(self.invertMouseY, forKey: .invertMouseY)
            try c.encode(self.smoothCamera, forKey: .smoothCamera)
            try c.encode(self.cameraSmoothing, forKey: .cameraSmoothing)
            try c.encode(self.starLabelMode, forKey: .starLabelMode)
            try c.encode(self.planetLabels, forKey: .planetLabels)
            try c.encode(self.moonLabels, forKey: .moonLabels)
            try c.encode(self.satelliteLabels, forKey: .satelliteLabels)
            try c.encode(self.deepSkyLabels, forKey: .deepSkyLabels)
            try c.encode(self.constellationLines, forKey: .constellationLines)
            try c.encode(self.orbitLines, forKey: .orbitLines)
            try c.encode(self.orbitLineOpacity, forKey: .orbitLineOpacity)
            try c.encode(self.eclipticEnabled, forKey: .eclipticEnabled)
            try c.encode(self.gridEnabled, forKey: .gridEnabled)
            try c.encode(self.scaleBarEnabled, forKey: .scaleBarEnabled)
            try c.encode(self.fpsCounterEnabled, forKey: .fpsCounterEnabled)
            try c.encode(self.maxDiskBudget, forKey: .maxDiskBudget)
            try c.encode(self.autoDownloadStandard, forKey: .autoDownloadStandard)
            try c.encode(self.liveDataEnabled, forKey: .liveDataEnabled)
            try c.encode(self.solarUpdateInterval, forKey: .solarUpdateInterval)
            try c.encode(self.tleUpdateInterval, forKey: .tleUpdateInterval)
            try c.encode(self.offlineMode, forKey: .offlineMode)
            try c.encode(self.nasaAPIKey, forKey: .nasaAPIKey)
            try c.encode(self.defaultTimeScale, forKey: .defaultTimeScale)
            try c.encode(self.nBodyEnabled, forKey: .nBodyEnabled)
            try c.encode(self.showTrails, forKey: .showTrails)
            try c.encode(self.trailLength, forKey: .trailLength)
        }
    }
    
    func save() {
        if let encoded = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(encoded, forKey: "appSettings")
        }
        EventSystem.post(.settingsChanged)
    }
    
    static func load() -> AppSettings {
        if let stored = UserDefaults.standard.data(forKey: "appSettings"),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: stored) {
            return decoded
        }
        // Force evaluation on main actor in nonisolated context may be tricky. Let's do nothing if unavailable.
        // Actually, since load() is nonisolated but AppSettings is @MainActor, we should ensure MainActor creation if possible.
        // Since load() is called from `nonisolated(unsafe) static let shared`, we can use MainActor.assumeIsolated to keep it clean.
        var app: AppSettings!
        MainActor.assumeIsolated {
            app = AppSettings()
        }
        return app
    }
    
    func reset() {
        qualityPreset = .high
        resolutionScale = 1.0
        msaaSamples = 4
        vsyncEnabled = true
        
        bloomEnabled = true
        bloomIntensity = 0.6
        bloomTightRadius = 4.0
        bloomWideRadius = 20.0
        bloomUltraRadius = 80.0
        anamorphicEnabled = true
        anamorphicIntensity = 0.3
        lensFlareEnabled = true
        filmGrainEnabled = false
        filmGrainIntensity = 0.02
        chromaticAberrationEnabled = false
        chromaticAberrationIntensity = 0.005
        tonemappingMode = .aces
        starTwinkleEnabled = true
        starTwinkleSpeed = 1.0
        atmosphereEnabled = true
        coronaEnabled = true
        granulationEnabled = true
        prominencesEnabled = true
        
        fieldOfView = 60.0
        mouseSensitivity = 1.0
        scrollSensitivity = 1.0
        invertMouseY = false
        smoothCamera = true
        cameraSmoothing = 0.1
        
        starLabelMode = .namedOnly
        planetLabels = true
        moonLabels = false
        satelliteLabels = false
        deepSkyLabels = false
        constellationLines = false
        orbitLines = true
        orbitLineOpacity = 0.4
        eclipticEnabled = false
        gridEnabled = false
        scaleBarEnabled = true
        fpsCounterEnabled = false
        
        maxDiskBudget = 25_000_000_000
        autoDownloadStandard = true
        liveDataEnabled = true
        solarUpdateInterval = 720.0
        tleUpdateInterval = 86400.0
        offlineMode = false
        nasaAPIKey = "DEMO_KEY"
        
        defaultTimeScale = 1.0
        nBodyEnabled = false
        showTrails = true
        trailLength = 200
    }
}
