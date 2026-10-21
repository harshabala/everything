import Foundation

enum PressureLevel {
    case normal, warning, critical
}

@MainActor
class StorageManager: ObservableObject {
    nonisolated(unsafe) private static var _shared_StorageManager: StorageManager = {
        var instance: StorageManager!
        MainActor.assumeIsolated {
            instance = StorageManager()
        }
        return instance
    }()
    nonisolated(unsafe) static var shared: StorageManager { _shared_StorageManager }
    
    @Published var budgetBytes: Int64
    @Published var usedBytes: Int64 = 0
    @Published var systemFreeBytes: Int64 = 0
    @Published var pressure: PressureLevel = .normal
    
    private var timer: Timer?
    
    private init() {
        let saved = UserDefaults.standard.object(forKey: "storageBudget")
        self.budgetBytes = (saved as? Int64) ?? 25_000_000_000
        startMonitoring()
    }
    
    func startMonitoring() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }
    
    func refresh() {
        let fm = FileManager.default
        let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        if let attrs = try? fm.attributesOfFileSystem(forPath: appSupport.path) {
            systemFreeBytes = (attrs[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
        }
        
        usedBytes = DatasetRegistry.shared.totalDownloadedSize()
        
        if Double(usedBytes) / Double(budgetBytes) > 0.95 || systemFreeBytes < 5_000_000_000 {
            pressure = .critical
            evictIfNeeded()
        } else if Double(usedBytes) / Double(budgetBytes) > 0.8 || systemFreeBytes < 10_000_000_000 {
            pressure = .warning
        } else {
            pressure = .normal
        }
    }
    
    func evictIfNeeded() {
        let registry = DatasetRegistry.shared
        var candidates = registry.datasets.values.filter { $0.isDownloaded && !$0.isPinned && $0.priority != .essential }
        candidates.sort { ($0.priority.rawValue > $1.priority.rawValue) || ($0.priority == $1.priority && ($0.lastAccessed ?? Date.distantPast) < ($1.lastAccessed ?? Date.distantPast)) }
        
        if let first = candidates.first {
            evict(datasetID: first.id)
            refresh()
        }
    }
    
    private func evict(datasetID: String) {
        guard var ds = DatasetRegistry.shared.datasets[datasetID] else { return }
        let fm = FileManager.default
        if let url = DatasetRegistry.shared.localURL(for: datasetID) {
            try? fm.removeItem(at: url)
        }
        ds.isDownloaded = false
        DatasetRegistry.shared.datasets[datasetID] = ds
        DatasetRegistry.shared.persist()
        EventSystem.post(.storageEvicted, userInfo: ["id": datasetID])
    }
    
    /// Deletes a downloaded dataset at the user's request (Dataset Manager trash button).
    func remove(_ id: String) {
        guard var ds = DatasetRegistry.shared.datasets[id] else { return }
        if let url = DatasetRegistry.shared.localURL(for: id) {
            try? FileManager.default.removeItem(at: url)
        }
        ds.isDownloaded = false
        ds.downloadedAt = nil
        DatasetRegistry.shared.datasets[id] = ds
        DatasetRegistry.shared.persist()
        refresh()
    }
    
    func setBudget(_ bytes: Int64) {
        let clamped = max(5_000_000_000, min(bytes, 40_000_000_000))
        budgetBytes = clamped
        UserDefaults.standard.set(clamped, forKey: "storageBudget")
        refresh()
    }
    
    func pin(_ id: String) {
        guard var ds = DatasetRegistry.shared.datasets[id] else { return }
        ds.isPinned = true
        DatasetRegistry.shared.datasets[id] = ds
        DatasetRegistry.shared.persist()
    }
    
    func unpin(_ id: String) {
        guard var ds = DatasetRegistry.shared.datasets[id] else { return }
        ds.isPinned = false
        DatasetRegistry.shared.datasets[id] = ds
        DatasetRegistry.shared.persist()
    }
    
    func formattedUsage() -> String {
        return String(format: "%.1f GB / %.1f GB", Double(usedBytes) / 1e9, Double(budgetBytes) / 1e9)
    }
}
