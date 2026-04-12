import XCTest
import simd
@testable import Everything

final class NBodySimulatorTests: XCTestCase {
    
    func testInstantiation() {
        let sim = NBodySimulator()
        XCTAssertNotNil(sim)
    }
    
    func testAddBody() {
        let sim = NBodySimulator()
        let id = sim.addBody(
            name: "TestBody",
            mass: 1e24,
            radius: 6371e3,
            position: SIMD3<Double>(1e11, 0, 0),
            velocity: SIMD3<Double>(0, 29780, 0),
            color: SIMD4<Float>(1, 1, 1, 1)
        )
        XCTAssertNotNil(id)
        XCTAssertEqual(sim.bodies.count, 1)
    }
    
    func testStep() {
        let sim = NBodySimulator()
        _ = sim.addBody(
            name: "Earth",
            mass: 5.972e24,
            radius: 6371e3,
            position: SIMD3<Double>(1.496e11, 0, 0),
            velocity: SIMD3<Double>(0, 29780, 0),
            color: SIMD4<Float>(0, 0.5, 1, 1)
        )
        
        let initialPos = sim.bodies[0].position
        sim.step(dt: 3600)
        XCTAssertNotEqual(sim.bodies[0].position, initialPos)
    }
    
    func testTotalEnergy() {
        let sim = NBodySimulator()
        _ = sim.addBody(
            name: "Earth",
            mass: 5.972e24,
            radius: 6371e3,
            position: SIMD3<Double>(1.496e11, 0, 0),
            velocity: SIMD3<Double>(0, 29780, 0),
            color: SIMD4<Float>(0, 0.5, 1, 1)
        )
        
        let energy = sim.computeTotalEnergy()
        XCTAssertNotEqual(energy, 0)
    }
    
    func testRemoveBody() {
        let sim = NBodySimulator()
        let id = sim.addBody(
            name: "TestBody",
            mass: 1e24,
            radius: 6371e3,
            position: SIMD3<Double>(0, 0, 0),
            velocity: SIMD3<Double>.zero,
            color: SIMD4<Float>(1, 1, 1, 1)
        )
        
        XCTAssertEqual(sim.bodies.count, 1)
        sim.removeBody(id: id)
        XCTAssertEqual(sim.bodies.count, 0)
    }
}