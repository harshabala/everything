import Foundation
import Metal
import simd

/// TODO: Implement a proper 3D camera with view and projection matrices.
struct Camera {
    var position: SIMD3<Float> = .zero
    var rotation: SIMD3<Float> = .zero
}
