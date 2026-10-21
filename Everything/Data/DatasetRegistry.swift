import Foundation

enum DataCategory: String, Codable, CaseIterable, Sendable {
    case stars, planets, satellites, sun, deepSky, textures, user
}

enum DataPriority: Int, Codable, Comparable, Sendable {
    case essential = 0
    case standard = 1
    case optional = 2
    
    static func < (lhs: DataPriority, rhs: DataPriority) -> Bool {
        return lhs.rawValue < rhs.rawValue
    }
}

struct DatasetInfo: Codable, Identifiable, Equatable, Sendable {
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
    
    /// Built-in catalogue. URLs are pinned to a fixed revision so the checksum stays valid.
    nonisolated static let defaultDatasets: [DatasetInfo] = [
        DatasetInfo(id: "hyg-v3", name: "HYG Star Catalog v4.1", description: "About 120,000 stars with positions, magnitudes and colours (astronexus/HYG-Database).", category: .stars, priority: .essential, downloadURL: "https://raw.githubusercontent.com/astronexus/HYG-Database/3bf37f4b2d5460e1278286320d1d62fab9b493c1/hyg/CURRENT/hygdata_v41.csv", mirrorURLs: [], sizeEstimateBytes: 33_932_548, sha256: "d9f69fd86bbf90a4e4d52b4c5c53eacfa6dfc0bfdef85bfd94f095e0bebe4ebd", localFilename: "hygdata_v41.csv", isDownloaded: false, isPinned: true, lastAccessed: nil, downloadedAt: nil, version: "4.1", readme: "CC BY-SA 4.0, David Nash / astronexus."),
        DatasetInfo(id: "opengcn", name: "OpenNGC Catalog", description: "NGC and IC deep-sky objects (mattiaverga/OpenNGC).", category: .deepSky, priority: .essential, downloadURL: "https://raw.githubusercontent.com/mattiaverga/OpenNGC/v20260501/database_files/NGC.csv", mirrorURLs: [], sizeEstimateBytes: 3_876_288, sha256: "840fe0c9ee1332e551b2e722a0e92726cd7b157914a3d2177602832aadd3aa9e", localFilename: "OpenNGC-v20260501.csv", isDownloaded: false, isPinned: true, lastAccessed: nil, downloadedAt: nil, version: "v20260501", readme: "CC BY-SA 4.0, Mattia Verga."),
        DatasetInfo(id: "de440-planets", name: "JPL DE440s Ephemeris", description: "High-precision planetary orbits. Not used yet: planet positions come from Keplerian elements.", category: .planets, priority: .optional, downloadURL: "https://ssd.jpl.nasa.gov/ftp/eph/planets/bsp/de440s.bsp", mirrorURLs: [], sizeEstimateBytes: 32_726_016, sha256: nil, localFilename: "de440s.bsp", isDownloaded: false, isPinned: false, lastAccessed: nil, downloadedAt: nil, version: "DE440s", readme: ""),
        DatasetInfo(id: "tle-stations", name: "Space Stations TLE", description: "ISS, Tiangong orbits.", category: .satellites, priority: .standard, downloadURL: "https://celestrak.org/NORAD/elements/gp.php?GROUP=stations&FORMAT=tle", mirrorURLs: [], sizeEstimateBytes: 5000, sha256: nil, localFilename: "tle-stations.txt", isDownloaded: false, isPinned: false, lastAccessed: nil, downloadedAt: nil, version: nil, readme: ""),
        DatasetInfo(id: "tle-active", name: "Active Satellites", description: "All active satellites.", category: .satellites, priority: .standard, downloadURL: "https://celestrak.org/NORAD/elements/gp.php?GROUP=active&FORMAT=tle", mirrorURLs: [], sizeEstimateBytes: 2_500_000, sha256: nil, localFilename: "tle-active.txt", isDownloaded: false, isPinned: false, lastAccessed: nil, downloadedAt: nil, version: nil, readme: "")
    ]

    /// Applies the built-in catalogue to a persisted registry: catalogue fields (URL, checksum,
    /// priority...) come from `defaults`, user state (pinned, access times) is kept, and a download
    /// only stays valid when the local file name did not change.
    nonisolated static func merged(persisted: [String: DatasetInfo], defaults: [DatasetInfo]) -> [String: DatasetInfo] {
        var result = persisted
        for def in defaults {
            guard let old = persisted[def.id] else {
                result[def.id] = def
                continue
            }
            var ds = def
            ds.isPinned = old.isPinned
            ds.lastAccessed = old.lastAccessed
            if old.localFilename == def.localFilename {
                ds.isDownloaded = old.isDownloaded
                ds.downloadedAt = old.downloadedAt
            }
            result[def.id] = ds
        }
        return result
    }

    private func registerDefaults() {
        let merged = Self.merged(persisted: datasets, defaults: Self.defaultDatasets)
        if merged != datasets {
            datasets = merged
            persist()
        }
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
