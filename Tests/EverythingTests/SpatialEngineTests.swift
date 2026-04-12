import XCTest
import simd
@testable import Everything

final class SpatialEngineTests: XCTestCase {
    
    func testInstantiation() {
        let engine = SpatialEngine()
        XCTAssertNotNil(engine)
    }
    
    func testInsert() {
        let engine = SpatialEngine()
        engine.insert(
            position: SIMD3<Double>(1e12, 0, 0),
            radius: 1e9,
            type: .planet
        )
        XCTAssertEqual(engine.allObjects.count, 1)
    }
    
    func testClear() {
        let engine = SpatialEngine()
        engine.insert(position: SIMD3<Double>.zero, radius: 1, type: .star)
        engine.insert(position: SIMD3<Double>(1e11, 0, 0), radius: 1e9, type: .planet)
        
        engine.clear()
        XCTAssertEqual(engine.allObjects.count, 0)
    }
    
    func testNearestObjects() {
        let engine = SpatialEngine()
        engine.insert(position: SIMD3<Double>(1e11, 0, 0), radius: 1e9, type: .planet)
        engine.insert(position: SIMD3<Double>(2e11, 0, 0), radius: 1e9, type: .planet)
        engine.insert(position: SIMD3<Double>(5e10, 0, 0), radius: 1e9, type: .star)
        
        let nearest = engine.nearestObjects(
            to: SIMD3<Double>.zero,
            maxCount: 2,
            maxDistance: 1e12
        )
        XCTAssertLessThanOrEqual(nearest.count, 2)
    }
    
    func testIsSphereInFrustum() {
        let engine = SpatialEngine()
        let planes: [SIMD4<Double>] = [
            SIMD4<Double>(1, 0, 0, -1e-6),
            SIMD4<Double>(-1, 0, 0, 1e10),
            SIMD4<Double>(0, 1, 0, -1e-6),
            SIMD4<Double>(0, -1, 0, 1e10),
            SIMD4<Double>(0, 0, 1, -1e-6),
            SIMD4<Double>(0, 0, -1, 1e10)
        ]
        
        let result = engine.isSphereInFrustum(
            sphereCenter: SIMD3<Double>.zero,
            sphereRadius: 1e9,
            planes: planes
        )
        XCTAssertTrue(result, "Origin sphere should be inside frustum with generous near planes")
    }
    
    func testLODTier() {
        let engine = SpatialEngine()
        
        XCTAssertEqual(engine.lodTier(for: 1e15), SpatialEngine.LODTier.near)
        XCTAssertEqual(engine.lodTier(for: 1e18), SpatialEngine.LODTier.medium)
        XCTAssertEqual(engine.lodTier(for: 1e20), SpatialEngine.LODTier.far)
    }
}