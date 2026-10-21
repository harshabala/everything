import Testing
import Foundation
import simd
@testable import Everything

struct KeplerianOrbitTests {
    
    @Test func testInstantiation() {
        let orbit = KeplerianOrbit()
        #expect(orbit != nil)
    }
    
    @Test func testJupiterElements() {
        let jupiter = KeplerianOrbit.jupiter
        #expect(jupiter.semiMajorAxis > 0)
        #expect(jupiter.eccentricity >= 0)
        #expect(jupiter.eccentricity < 1)
    }
    
    @Test func testAllPlanetsCount() {
        let planets = KeplerianOrbit.allPlanets
        #expect(planets.count == 9)
    }
    
    @Test func testPosition() {
        let orbit = KeplerianOrbit()
        let jupiter = KeplerianOrbit.jupiter
        let pos = orbit.position(elements: jupiter, at: 2451545.0)
        #expect(pos != SIMD3<Double>.zero)
    }
    
    @Test func testOrbitPath() {
        let orbit = KeplerianOrbit()
        let jupiter = KeplerianOrbit.jupiter
        let path = orbit.orbitPath(elements: jupiter, numPoints: 100)
        #expect(path.count == 100)
    }
    
    @Test func testSolveKeplerEquation() {
        let orbit = KeplerianOrbit()
        let E = orbit.solveKeplerEquation(M: .pi / 4, e: 0.05)
        #expect(E > 0)
    }
    
    @Test func testOrbitalPeriod() {
        let jupiter = KeplerianOrbit.jupiter
        #expect(jupiter.orbitalPeriod > 0)
    }
}