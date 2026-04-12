import Foundation

extension Notification.Name {
    static let objectSelected = Notification.Name("EverythingObjectSelected")
    static let focusCamera = Notification.Name("EverythingFocusCamera")
    static let injectBlackHole = Notification.Name("EverythingInjectBlackHole")
    static let injectComet = Notification.Name("EverythingInjectComet")
    static let timeChanged = Notification.Name("EverythingTimeChanged")
    static let settingsChanged = Notification.Name("EverythingSettingsChanged")
    static let datasetDownloaded = Notification.Name("EverythingDatasetDownloaded")
    static let storageEvicted = Notification.Name("EverythingStorageEvicted")
    static let liveDataUpdated = Notification.Name("EverythingLiveDataUpdated")
    static let spaceWeatherAlert = Notification.Name("EverythingSpaceWeatherAlert")
    static let appReady = Notification.Name("EverythingAppReady")
    static let screenshotSaved = Notification.Name("EverythingScreenshotSaved")
    static let screenshotRequested = Notification.Name("EverythingScreenshotRequested")
    static let hygStarsLoaded = Notification.Name("EV.hygStarsLoaded")
    static let tlesLoaded = Notification.Name("EV.tlesLoaded")
    static let ngcLoaded = Notification.Name("EV.ngcLoaded")
    static let sdoImageryUpdated = Notification.Name("EV.sdoImageryUpdated")
    static let cameraFlyTo = Notification.Name("EV.cameraFlyTo")
}

enum EventSystem {
    static func post(_ name: Notification.Name, userInfo: [String: Any]? = nil) {
        NotificationCenter.default.post(name: name, object: nil, userInfo: userInfo)
    }

    static func observe(_ name: Notification.Name, handler: @escaping (Notification) -> Void) -> NSObjectProtocol {
        return NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main, using: handler)
    }
}
