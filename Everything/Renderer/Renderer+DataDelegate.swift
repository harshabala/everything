import Foundation
import Metal
import simd
import MetalKit

struct InjectedBlackHole {
    let id: UUID
    let mass: Double
    let spin: Double
    let position: SIMD3<Double>
    let showAccretionDisk: Bool
}

struct InjectedComet {
    let id: UUID
    let elements: OrbitalElements
}

extension Renderer {
    var bridgeData: RendererBridgeData {
        get {
            if let existing = objc_getAssociatedObject(self, &RendererBridgeData.associatedKey) as? RendererBridgeData {
                return existing
            }
            let newData = RendererBridgeData()
            objc_setAssociatedObject(self, &RendererBridgeData.associatedKey, newData, .OBJC_ASSOCIATION_RETAIN)
            return newData
        }
    }
}

class RendererBridgeData: NSObject {
    static var associatedKey: UInt8 = 0

    var planetPositions: [String: SIMD3<Double>] = [:]
    var injectedBlackHoles: [InjectedBlackHole] = []
    var injectedComets: [InjectedComet] = []
    var currentJulianDate: Double = 2451545.0
    var settings: AppSettings?

    let orbitRendererRef = KeplerianOrbit()
    let catalog = SolarSystemCatalog()
    let planetNames = ["mercury", "venus", "earth", "mars", "jupiter", "saturn", "uranus", "neptune", "pluto"]
}

extension Renderer: RendererDataDelegate {
    func updateStars(_ stars: [HYGStar]) {
        starRenderer.loadStars(stars: stars)
        spatialEngine?.clear()
        for star in stars {
            spatialEngine?.insert(position: star.position, radius: 0, type: .star)
        }
    }

    func updateSatellites(_ records: [TLERecord], at date: Date) {
        satelliteRenderer.loadSatellites(from: records, at: date)
    }

    func updatePlanetPositions(_ positions: [String: SIMD3<Double>]) {
        planetPositions = positions
        bridgeData.planetPositions = positions
    }

    func updateTime(_ date: Date, julianDate: Double) {
        bridgeData.currentJulianDate = julianDate
    }

    func updateSettings(_ settings: AppSettings) {
        bridgeData.settings = settings

        uniforms.bloomIntensity = settings.bloomEnabled ? settings.bloomIntensity : 0
        uniforms.starTwinkleSpeed = settings.starTwinkleEnabled ? settings.starTwinkleSpeed : 0
        camera.fov = settings.fieldOfView * (.pi / 180.0)
    }

    func injectBlackHole(mass: Double, spin: Double, position: SIMD3<Double>, showAccretionDisk: Bool) {
        let id = UUID()
        bridgeData.injectedBlackHoles.append(InjectedBlackHole(
            id: id, mass: mass, spin: spin, position: position, showAccretionDisk: showAccretionDisk
        ))
    }

    func injectComet(elements: OrbitalElements) {
        let id = UUID()
        bridgeData.injectedComets.append(InjectedComet(id: id, elements: elements))
    }

    func removeInjectedObject(id: UUID) {
        bridgeData.injectedBlackHoles.removeAll { $0.id == id }
        bridgeData.injectedComets.removeAll { $0.id == id }
    }

    func loadDeepSkyObjects(_ objects: [NGCObject]) {
        deepSkyRenderer.loadObjects(objects)
    }

    func loadConstellationData(_ stars: [HYGStar]) {
        constellationRenderer.buildLines(from: ConstellationCatalog.shared, stars: stars)
    }

    func flyCameraTo(_ target: SIMD3<Double>) {
        camera.flyTo(target: target, duration: 3.0)
    }
}