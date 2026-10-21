import Testing
import Foundation
import Metal
import MetalKit
import simd
@testable import Everything

struct MetalIntegrationTests {
    
    @Test func testMetalDeviceAvailable() {
        let device = MTLCreateSystemDefaultDevice()
        #expect(device != nil, "Metal device should be available on this Mac")
    }
    
    @Test func testCommandQueueCreation() {
        guard let device = MTLCreateSystemDefaultDevice() else {
            return // no Metal device on this machine
        }
        let queue = device.makeCommandQueue()
        #expect(queue != nil, "Should create command queue")
    }
    
    @Test func testKeplerianOrbitForAllPlanets() {
        let orbit = KeplerianOrbit()
        let now = 2460400.0 // ~2024
        
        let planets = KeplerianOrbit.allPlanets
        #expect(planets.count == 9, "Should have 9 planets (including Pluto)")
        
        for elements in planets {
            let pos = orbit.position(elements: elements, at: now)
            #expect(pos != SIMD3<Double>.zero, "Planet position should not be zero")
            
            let dist = simd_length(pos)
            #expect(dist > 1e9, "Planet should be far from origin")
            #expect(dist < 1e14, "Planet should be within solar system")
        }
    }
    
    @Test func testSolarSystemCatalogAccessible() {
        let catalog = SolarSystemCatalog.shared
        #expect(!(catalog.catalog.isEmpty), "Solar system catalog should not be empty")
        #expect(catalog.catalog["earth"] != nil, "Earth should be in catalog")
    }
}