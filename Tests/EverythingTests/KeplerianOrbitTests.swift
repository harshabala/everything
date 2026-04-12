import XCTest
import simd
@testable import Everything

final class KeplerianOrbitTests: XCTestCase {
    
    func testInstantiation() {
        let orbit = KeplerianOrbit()
        XCTAssertNotNil(orbit)
    }
    
    func testJupiterElements() {
        let jupiter = KeplerianOrbit.jupiter
        XCTAssertGreaterThan(jupiter.semiMajorAxis, 0)
        XCTAssertGreaterThanOrEqual(jupiter.eccentricity, 0)
        XCTAssertLessThan(jupiter.eccentricity, 1)
    }
    
    func testAllPlanetsCount() {
        let planets = KeplerianOrbit.allPlanets
        XCTAssertEqual(planets.count, 9)
    }
    
    func testPosition() {
        let orbit = KeplerianOrbit()
        let jupiter = KeplerianOrbit.jupiter
        let pos = orbit.position(elements: jupiter, at: 2451545.0)
        XCTAssertNotEqual(pos, SIMD3<Double>.zero)
    }
    
    func testOrbitPath() {
        let orbit = KeplerianOrbit()
        let jupiter = KeplerianOrbit.jupiter
        let path = orbit.orbitPath(elements: jupiter, numPoints: 100)
        XCTAssertEqual(path.count, 100)
    }
    
    func testSolveKeplerEquation() {
        let orbit = KeplerianOrbit()
        let E = orbit.solveKeplerEquation(M: .pi / 4, e: 0.05)
        XCTAssertGreaterThan(E, 0)
    }
    
    func testOrbitalPeriod() {
        let jupiter = KeplerianOrbit.jupiter
        XCTAssertGreaterThan(jupiter.orbitalPeriod, 0)
    }
}