import Testing
import simd
@testable import Everything

struct CameraProjectionTests {
    private func ndcDepth(_ viewZ: Float, _ camera: Camera) -> Float? {
        let clip = camera.projectionMatrix * SIMD4<Float>(0, 0, viewZ, 1)
        guard clip.w > 0 else { return nil }
        return clip.z / clip.w
    }

    @Test func pointsInFrontOfTheCameraLandInsideMetalsDepthRange() throws {
        let camera = Camera(position: .zero, fov: .pi / 3, nearPlane: 0.1, farPlane: 1e15, aspect: 16.0 / 9.0, exposure: 1.0)
        for z: Float in [-0.2, -1, -10, -1e4, -1e9] {
            let depth = try #require(ndcDepth(z, camera), "w <= 0 at z=\(z)")
            #expect(depth >= 0 && depth <= 1, "z=\(z) depth=\(depth)")
        }
    }

    @Test func depthIncreasesWithDistance() throws {
        let camera = Camera(position: .zero, fov: .pi / 3, nearPlane: 0.1, farPlane: 1e15, aspect: 1, exposure: 1.0)
        let near = try #require(ndcDepth(-1, camera))
        let far = try #require(ndcDepth(-100, camera))
        #expect(near < far)
    }
}
