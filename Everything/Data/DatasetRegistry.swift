import Foundation

enum DataCategory: String, Codable, CaseIterable {
    case stars, planets, satellites, sun, deepSky, textures, user
}

enum DataPriority: Int, Codable, Comparable {
    case essential = 0
    case standard = 1
    case optional = 2
    
    static func < (lhs: DataPriority, rhs: DataPriority) -> Bool {
        return lhs.rawValue < rhs.rawValue
    }
}

struct DatasetInfo: Codable, Identifiable {
    let id: String
    let name: String
    let description: String
    let category: DataCategory
    let priority: DataPriority
    let downloadURL: String
    let mirrorURLs: [String]
    let sizeEstimateBytes: Int64
    let sha256: String?
    
    var localFilename: String
    var isDownloaded: Bool
    var isPinned: Bool
    var lastAccessed: Date?
    var downloadedAt: Date?
    var version: String?
    var readme: String
}

@MainActor
class DatasetRegistry: ObservableObject {
    nonisolated(unsafe) private static var _shared_DatasetRegistry: DatasetRegistry = {
        var instance: DatasetRegistry!
        MainActor.assumeIsolated {
            instance = DatasetRegistry()
        }
        return instance
    }()
    nonisolated(unsafe) static var shared: DatasetRegistry { _shared_DatasetRegistry }
    
    @Published var datasets: [String: DatasetInfo] = [:]
    private let registryURL: URL
    
    private init() {
        let fm = FileManager.default
        guard let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            registryURL = URL(fileURLWithPath: "/tmp/Everything/registry.json")
            load()
            registerDefaults()
            return
        }
        let appSupportPath = appSupport.appendingPathComponent("Everything")
        try? fm.createDirectory(at: appSupportPath, withIntermediateDirectories: true)
        registryURL = appSupportPath.appendingPathComponent("registry.json")
        load()
        registerDefaults()
    }
    
    private func registerDefaults() {
        let defaultSets = [
            DatasetInfo(id: "hyg-v3", name: "HYG Star Catalog v3", description: "Standard stellar database.", category: .stars, priority: .essential, downloadURL: "https://example.com/hyg-v3.csv", mirrorURLs: [], sizeEstimateBytes: 4_000_000, sha256: nil, localFilename: "hyg-v3.csv", isDownloaded: false, isPinned: true, lastAccessed: nil, downloadedAt: nil, version: "3.0", readme: ""),
            DatasetInfo(id: "opengcn", name: "OpenNGC Catalog", description: "Deep sky objects.", category: .deepSky, priority: .essential, downloadURL: "https://example.com/opengcn.csv", mirrorURLs: [], sizeEstimateBytes: 2_000_000, sha256: nil, localFilename: "opengcn.csv", isDownloaded: false, isPinned: true, lastAccessed: nil, downloadedAt: nil, version: "1.0", readme: ""),
            DatasetInfo(id: "de440-planets", name: "JPL DE440 Ephemeris", description: "High-precision planetary orbits.", category: .planets, priority: .essential, downloadURL: "https://example.com/de440.bsp", mirrorURLs: [], sizeEstimateBytes: 31_000_000, sha256: nil, localFilename: "de440.bsp", isDownloaded: false, isPinned: true, lastAccessed: nil, downloadedAt: nil, version: "DE440", readme: ""),
            DatasetInfo(id: "tle-stations", name: "Space Stations TLE", description: "ISS, Tiangong orbits.", category: .satellites, priority: .standard, downloadURL: "https://celestrak.com/NORAD/elements/stations.txt", mirrorURLs: [], sizeEstimateBytes: 5000, sha256: nil, localFilename: "tle-stations.txt", isDownloaded: false, isPinned: false, lastAccessed: nil, downloadedAt: nil, version: nil, readme: ""),
            DatasetInfo(id: "tle-active", name: "Active Satellites", description: "All active satellites.", category: .satellites, priority: .standard, downloadURL: "https://celestrak.com/NORAD/elements/active.txt", mirrorURLs: [], sizeEstimateBytes: 500_000, sha256: nil, localFilename: "tle-active.txt", isDownloaded: false, isPinned: false, lastAccessed: nil, downloadedAt: nil, version: nil, readme: "")
        ]
        
        var changed = false
        for ds in defaultSets {
            if datasets[ds.id] == nil {
                datasets[ds.id] = ds
                changed = true
            }
        }
        if changed { persist() }
    }
    
    func persist() {
        if let data = try? JSONEncoder().encode(datasets) {
            try? data.write(to: registryURL)
        }
    }
    
    func load() {
        if let data = try? Data(contentsOf: registryURL),
           let decoded = try? JSONDecoder().decode([String: DatasetInfo].self, from: data) {
            datasets = decoded
        }
    }
    
    func markDownloaded(id: String, at url: URL) {
        guard var ds = datasets[id] else { return }
        ds.isDownloaded = true
        ds.downloadedAt = Date()
        ds.lastAccessed = Date()
        datasets[id] = ds
        persist()
    }
    
    func markAccessed(id: String) {
        guard var ds = datasets[id] else { return }
        ds.lastAccessed = Date()
        datasets[id] = ds
        persist()
    }
    
    func localURL(for id: String) -> URL? {
        guard let ds = datasets[id], ds.isDownloaded else { return nil }
        return datasetsDirectory().appendingPathComponent(ds.localFilename)
    }
    
    func datasetsDirectory() -> URL {
        let fm = FileManager.default
        guard let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return URL(fileURLWithPath: "/tmp/Everything/datasets")
        }
        let url = appSupport.appendingPathComponent("Everything/datasets")
        try? fm.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
    
    func totalDownloadedSize() -> Int64 {
        datasets.values.filter { $0.isDownloaded }.reduce(0) { $0 + $1.sizeEstimateBytes }
    }
    
    func missingEssential() -> [DatasetInfo] {
        datasets.values.filter { $0.priority == .essential && !$0.isDownloaded }
    }
    
    func datasetsByCategory() -> [DataCategory: [DatasetInfo]] {
        Dictionary(grouping: Array(datasets.values), by: { $0.category })
    }
}
