import Foundation
import Metal
import simd
import Combine
import AppKit

@MainActor protocol RendererDataDelegate: AnyObject {
    func updateStars(_ stars: [HYGStar])
    func updateSatellites(_ records: [TLERecord], at date: Date)
    func updatePlanetPositions(_ positions: [String: SIMD3<Double>])
    func updateTime(_ date: Date, julianDate: Double)
    func updateSettings(_ settings: AppSettings)
    func injectBlackHole(mass: Double, spin: Double, position: SIMD3<Double>, showAccretionDisk: Bool)
    func injectComet(elements: OrbitalElements)
    func removeInjectedObject(id: UUID)
    func loadDeepSkyObjects(_ objects: [NGCObject])
    func loadConstellationData(_ stars: [HYGStar])
    func flyCameraTo(_ target: SIMD3<Double>)
}

@MainActor
class RendererBridge {
    static let shared = RendererBridge()
    weak var renderer: RendererDataDelegate?
    private var cancellables = Set<AnyCancellable>()
    private let orbitCalculator = KeplerianOrbit()
    private let planetNames = ["mercury", "venus", "earth", "mars", "jupiter", "saturn", "uranus", "neptune", "pluto"]

    var currentPlanetPositions: [String: SIMD3<Double>] = [:]
    var currentHygStars: [HYGStar] = []

    private init() {}

    func bind(to coordinator: AppCoordinator) {
        let timeController = TimeController.shared
        let settings = AppSettings.shared

        timeController.$currentDate
            .throttle(for: .milliseconds(50), scheduler: RunLoop.main, latest: true)
            .sink { [weak self] date in
                let jd = TimeController.toJulianDate(date)
                self?.updateTime(date, julianDate: jd)
                self?.updatePlanetPositions(for: date, jd: jd)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .settingsChanged)
            .sink { [weak self] _ in
                self?.renderer?.updateSettings(AppSettings.shared)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .focusCamera)
            .compactMap { $0.object as? String }
            .sink { [weak self] objectID in
                self?.focusCameraOn(objectID, coordinator: coordinator)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .cameraFlyTo)
            .compactMap { $0.object as? SIMD3<Double> }
            .sink { [weak self] position in
                self?.renderer?.flyCameraTo(position)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .injectBlackHole)
            .sink { notification in
                guard let userInfo = notification.userInfo else { return }
                let mass = userInfo["mass"] as? Double ?? 1e30
                let spin = userInfo["spin"] as? Double ?? 0.0
                let position = userInfo["position"] as? SIMD3<Double> ?? SIMD3<Double>(0, 0, 0)
                let showDisk = userInfo["showAccretionDisk"] as? Bool ?? true
                RendererBridge.shared.renderer?.injectBlackHole(mass: mass, spin: spin, position: position, showAccretionDisk: showDisk)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .injectComet)
            .compactMap { $0.userInfo?["elements"] as? OrbitalElements }
            .sink { [weak self] elements in
                self?.renderer?.injectComet(elements: elements)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .hygStarsLoaded)
            .sink { [weak self] _ in
                let stars = coordinator.hygStars
                self?.currentHygStars = stars
                self?.renderer?.updateStars(stars)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .tlesLoaded)
            .sink { [weak self] _ in
                let satellites = coordinator.satellites
                let date = TimeController.shared.currentDate
                self?.renderer?.updateSatellites(satellites, at: date)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .ngcLoaded)
            .sink { [weak self] _ in
                let objects = coordinator.deepSkyObjects
                self?.renderer?.loadDeepSkyObjects(objects)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .hygStarsLoaded)
            .sink { [weak self] _ in
                let stars = coordinator.hygStars
                self?.renderer?.loadConstellationData(stars)
            }
            .store(in: &cancellables)

        renderer?.updateSettings(settings)
    }

    private func focusCameraOn(_ objectID: String, coordinator: AppCoordinator) {
        if let pos = coordinator.searchIndex.search(query: objectID, limit: 1).first?.entry.position {
            renderer?.flyCameraTo(pos)
            return
        }

        if let position = currentPlanetPositions[objectID.lowercased()] {
            renderer?.flyCameraTo(position)
            return
        }

        if let star = currentHygStars.first(where: { $0.properName == objectID || $0.name == objectID }) {
            renderer?.flyCameraTo(star.position)
            return
        }

        if let tle = coordinator.satellites.first(where: { $0.name.lowercased().contains(objectID.lowercased()) }) {
            let propagator = SGP4Propagator()
            if let (pos, _) = propagator.propagate(tle: tle, at: TimeController.shared.currentDate) {
                let ecef = propagator.eciToEcef(eciPos: pos, at: TimeController.shared.currentDate)
                renderer?.flyCameraTo(SIMD3<Double>(ecef.x * 1000, ecef.y * 1000, ecef.z * 1000))
            }
        }
    }

    private func updateTime(_ date: Date, julianDate: Double) {
        renderer?.updateTime(date, julianDate: julianDate)
    }

    private func updatePlanetPositions(for date: Date, jd: Double) {
        var positions: [String: SIMD3<Double>] = [:]
        let allPlanets = KeplerianOrbit.allPlanets
        for (index, name) in planetNames.enumerated() {
            guard index < allPlanets.count else { break }
            let elements = allPlanets[index]
            let position = orbitCalculator.position(elements: elements, at: jd)
            positions[name] = position
        }
        currentPlanetPositions = positions
        renderer?.updatePlanetPositions(positions)
    }
}