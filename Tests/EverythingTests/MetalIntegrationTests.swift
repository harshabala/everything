import XCTest
import Metal
import MetalKit
import simd
@testable import Everything

final class MetalIntegrationTests: XCTestCase {
    
    func testMetalDeviceAvailable() {
        let device = MTLCreateSystemDefaultDevice()
        XCTAssertNotNil(device, "Metal device should be available on this Mac")
    }
    
    func testCommandQueueCreation() {
        guard let device = MTLCreateSystemDefaultDevice() else {
            XCTSkip("No Metal device")
            return
        }
        let queue = device.makeCommandQueue()
        XCTAssertNotNil(queue, "Should create command queue")
    }
    
    func testKeplerianOrbitForAllPlanets() {
        let orbit = KeplerianOrbit()
        let now = 2460400.0 // ~2024
        
        let planets = KeplerianOrbit.allPlanets
        XCTAssertEqual(planets.count, 9, "Should have 9 planets (including Pluto)")
        
        for elements in planets {
            let pos = orbit.position(elements: elements, at: now)
            XCTAssertNotEqual(pos, SIMD3<Double>.zero, "Planet position should not be zero")
            
            let dist = simd_length(pos)
            XCTAssertGreaterThan(dist, 1e9, "Planet should be far from origin")
            XCTAssertLessThan(dist, 1e14, "Planet should be within solar system")
        }
    }
    
    func testSolarSystemCatalogAccessible() {
        let catalog = SolarSystemCatalog.shared
        XCTAssertFalse(catalog.catalog.isEmpty, "Solar system catalog should not be empty")
        XCTAssertNotNil(catalog.catalog["earth"], "Earth should be in catalog")
    }
}