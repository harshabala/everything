import Foundation
import simd

struct Bookmark: Codable, Identifiable {
    let id: UUID
    var name: String
    let savedAt: Date
    let cameraPosition: SIMD3<Float>
    let cameraTarget: SIMD3<Float>
    let cameraUp: SIMD3<Float>
    let timeScaleAtSave: Double
    let simulatedDateAtSave: Date
    var thumbnailData: Data?
}

@MainActor
class BookmarkManager: ObservableObject {
    nonisolated(unsafe) private static var _shared_BookmarkManager: BookmarkManager = {
        var instance: BookmarkManager!
        MainActor.assumeIsolated {
            instance = BookmarkManager()
        }
        return instance
    }()
    nonisolated(unsafe) static var shared: BookmarkManager { _shared_BookmarkManager }
    
    @Published var bookmarks: [Bookmark] = []
    private let url: URL
    
    private init() {
        let fm = FileManager.default
        guard let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            url = URL(fileURLWithPath: "/tmp/Everything/bookmarks.json")
            load()
            return
        }
        let appSupportPath = appSupport.appendingPathComponent("Everything")
        try? fm.createDirectory(at: appSupportPath, withIntermediateDirectories: true)
        url = appSupportPath.appendingPathComponent("bookmarks.json")
        load()
    }
    
    func save(name: String, position: SIMD3<Float>, target: SIMD3<Float>, up: SIMD3<Float>, timeScale: Double, date: Date, thumbnail: Data?) -> Bookmark {
        let b = Bookmark(id: UUID(), name: name, savedAt: Date(), cameraPosition: position, cameraTarget: target, cameraUp: up, timeScaleAtSave: timeScale, simulatedDateAtSave: date, thumbnailData: thumbnail)
        bookmarks.insert(b, at: 0)
        if bookmarks.count > 50 { bookmarks.removeLast() }
        persist()
        return b
    }
    
    func delete(id: UUID) {
        bookmarks.removeAll { $0.id == id }
        persist()
    }
    
    func rename(id: UUID, to name: String) {
        if let idx = bookmarks.firstIndex(where: { $0.id == id }) {
            bookmarks[idx].name = name
            persist()
        }
    }
    
    private func persist() {
        if let data = try? JSONEncoder().encode(bookmarks) {
            try? data.write(to: url)
        }
    }
    
    private func load() {
        if let data = try? Data(contentsOf: url),
           let b = try? JSONDecoder().decode([Bookmark].self, from: data) {
            bookmarks = b
        }
    }
}
