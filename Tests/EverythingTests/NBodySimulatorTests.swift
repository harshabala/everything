import Testing
import Foundation
import simd
@testable import Everything

struct NBodySimulatorTests {
    
    @Test func testInstantiation() {
        let sim = NBodySimulator()
        #expect(sim != nil)
    }
    
    @Test func testAddBody() {
        let sim = NBodySimulator()
        let id = sim.addBody(
            name: "TestBody",
            mass: 1e24,
            radius: 6371e3,
            position: SIMD3<Double>(1e11, 0, 0),
            velocity: SIMD3<Double>(0, 29780, 0),
            color: SIMD4<Float>(1, 1, 1, 1)
        )
        #expect(id != nil)
        #expect(sim.bodies.count == 1)
    }
    
    @Test func testStep() {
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
        #expect(sim.bodies[0].position != initialPos)
    }
    
    @Test func testTotalEnergy() {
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
        #expect(energy != 0)
    }
    
    @Test func testRemoveBody() {
        let sim = NBodySimulator()
        let id = sim.addBody(
            name: "TestBody",
            mass: 1e24,
            radius: 6371e3,
            position: SIMD3<Double>(0, 0, 0),
            velocity: SIMD3<Double>.zero,
            color: SIMD4<Float>(1, 1, 1, 1)
        )
        
        #expect(sim.bodies.count == 1)
        sim.removeBody(id: id)
        #expect(sim.bodies.count == 0)
    }
}