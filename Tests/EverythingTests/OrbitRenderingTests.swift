import Testing
import Foundation
import simd
@testable import Everything

struct OrbitRenderingTests {
    
    @Test func testOrbitPathGeneration() {
        let orbit = KeplerianOrbit()
        
        guard let earthElements = KeplerianOrbit.allPlanets.first else {
            Issue.record("No planets available")
            return
        }
        
        let path = orbit.orbitPath(elements: earthElements, numPoints: 360)
        #expect(path.count == 360, "Should generate 360 orbit points")
        
        let first = path[0]
        let last = path[path.count - 1]
        let closed = simd_distance(first, last) / simd_length(first)
        #expect(closed < 0.05, "Orbit path should be closed (within 5% relative distance)")
    }
    
    @Test func testPlanetPositionsAreDiverse() {
        let orbit = KeplerianOrbit()
        let jd = 2460400.0
        
        var positions: [Double] = []
        for elements in KeplerianOrbit.allPlanets {
            let pos = orbit.position(elements: elements, at: jd)
            positions.append(simd_length(pos))
        }
        
        let unique = Set(positions)
        #expect(unique.count == positions.count, "All planets should have unique distances")
    }
}