import Foundation
import Metal
import simd

class Camera {
    var position: SIMD3<Double>
    var orientation: Quaternion
    var fov: Float
    var nearPlane: Float
    var farPlane: Float
    var aspect: Float
    var exposure: Float

    private var flyTarget: SIMD3<Double>?
    private var flyDuration: Double = 0
    private var flyElapsed: Double = 0
    private var flyStartPos: SIMD3<Double>?
    private var flyStartOrientation: Quaternion?

    enum ScaleLevel: Int, CaseIterable {
        case surface
        case orbital
        case planetary
        case stellar
        case galactic
        case intergalactic
        case cosmic

        var speedMetersPerSecond: Float {
            switch self {
            case .surface: return 1.0
            case .orbital: return 1000.0
            case .planetary: return 10_000_000.0
            case .stellar: return 1.496e11
            case .galactic: return 9.461e15
            case .intergalactic: return 3.0857e19
            case .cosmic: return 3.0857e22
            }
        }

        var label: String {
            switch self {
            case .surface: return "Surface"
            case .orbital: return "Orbital"
            case .planetary: return "Planetary"
            case .stellar: return "Stellar"
            case .galactic: return "Galactic"
            case .intergalactic: return "Intergalactic"
            case .cosmic: return "Cosmic"
            }
        }
    }

    var currentScaleLevel: ScaleLevel {
        let dist = Float(nearestReferenceDistance)
        if dist < 100_000 { return .surface }
        if dist < 1e8 { return .orbital }
        if dist < 1e12 { return .planetary }
        if dist < 1e16 { return .stellar }
        if dist < 1e20 { return .galactic }
        if dist < 1e23 { return .intergalactic }
        return .cosmic
    }

    var speedMultiplier: Float {
        return currentScaleLevel.speedMetersPerSecond
    }

    var nearestReferenceDistance: Double {
        let earthRadius: Double = 6.371e6
        let earthOrbit: Double = 1.496e11
        let nearestStar: Double = 4.0 * 9.461e15
        let galaxyRadius: Double = 4.73e20
        let nearestGalaxy: Double = 2.5e6 * 3.0857e16
        let distances = [
            abs(length(position) - earthRadius),
            abs(length(position) - earthOrbit),
            abs(length(position) - nearestStar),
            abs(length(position) - galaxyRadius),
            abs(length(position) - nearestGalaxy),
            length(position)
        ]
        return distances.min() ?? length(position)
    }

    init(position: SIMD3<Double> = .zero,
         orientation: Quaternion = Quaternion(),
         fov: Float = .pi / 3,
         nearPlane: Float = 0.1,
         farPlane: Float = 1e15,
         aspect: Float = 16 / 9,
         exposure: Float = 1.0) {
        self.position = position
        self.orientation = orientation
        self.fov = fov
        self.nearPlane = nearPlane
        self.farPlane = farPlane
        self.aspect = aspect
        self.exposure = exposure
    }

    var viewMatrix: float4x4 {
        let rot = orientation.toMatrix()
        let pos = SIMD3<Float>(position)
        return rot * float4x4.translation(-pos)
    }

    var projectionMatrix: float4x4 {
        return float4x4.logarithmicPerspective(
            fovRadians: fov,
            aspect: aspect,
            near: nearPlane,
            far: farPlane
        )
    }

    func orbit(around target: SIMD3<Double>, deltaX: Float, deltaY: Float) {
        let offset = position - target
        let dist = length(offset)
        let yawQuat = Quaternion(angle: deltaX, axis: SIMD3<Float>(0, 1, 0))
        let right = SIMD3<Float>(normalize(
            cross(SIMD3<Double>(0, 1, 0), dist > 0 ? normalize(offset) : SIMD3<Double>(0, 0, -1))
        ))
        let pitchQuat = Quaternion(angle: deltaY, axis: right)
        let combined = yawQuat * pitchQuat
        let rotMat = combined.toMatrix()
        let r = rotMat * SIMD4<Float>(SIMD3<Float>(offset), 1.0)
        let newOffset = SIMD3<Double>(Double(r.x), Double(r.y), Double(r.z))
        position = target + newOffset
        orientation = combined * orientation
    }

    func zoom(delta: Float) {
        let dist = Float(max(length(position), 1.0))
        let factor = 1.0 - delta * 0.1
        let newDist = dist * factor
        let clampedDist = max(newDist, 0.1)
        let dir = normalize(SIMD3<Float>(position))
        let newPos = SIMD3<Double>(dir) * Double(clampedDist)
        position = newPos
    }

    func freeFly(forward: Float, right: Float, up: Float) {
        let speed = speedMultiplier
        let rotMat = orientation.toMatrix()
        let f = rotMat * SIMD4<Float>(0, 0, -1, 0)
        let fwd = SIMD3<Double>(Double(f.x), Double(f.y), Double(f.z))
        let r = rotMat * SIMD4<Float>(1, 0, 0, 0)
        let rgt = SIMD3<Double>(Double(r.x), Double(r.y), Double(r.z))
        let u = rotMat * SIMD4<Float>(0, 1, 0, 0)
        let upDir = SIMD3<Double>(Double(u.x), Double(u.y), Double(u.z))
        position += fwd * Double(forward * speed)
        position += rgt * Double(right * speed)
        position += upDir * Double(up * speed)
    }

    func lookAt(target: SIMD3<Double>) {
        let direction = SIMD3<Float>(normalize(target - position))
        let eye = SIMD3<Float>(position)
        let view = float4x4.lookAt(eye: eye, center: eye + direction, up: SIMD3<Float>(0, 1, 0))
        orientation = Quaternion()
        let rotPart = float4x4(
            view.columns.0,
            view.columns.1,
            view.columns.2,
            SIMD4<Float>(0, 0, 0, 1)
        )
        let trace = rotPart.columns.0.x + rotPart.columns.1.y + rotPart.columns.2.z
        if trace > 0 {
            let s = sqrt(trace + 1) * 2
            orientation = Quaternion(
                x: (rotPart.columns.2.y - rotPart.columns.1.z) / s,
                y: (rotPart.columns.0.z - rotPart.columns.2.x) / s,
                z: (rotPart.columns.1.x - rotPart.columns.0.y) / s,
                w: s / 4
            )
        } else {
            let maxDiag = max(rotPart.columns.0.x, max(rotPart.columns.1.y, rotPart.columns.2.z))
            if maxDiag == rotPart.columns.0.x {
                let s = sqrt(1 + rotPart.columns.0.x - rotPart.columns.1.y - rotPart.columns.2.z) * 2
                orientation = Quaternion(
                    x: s / 4,
                    y: (rotPart.columns.1.x + rotPart.columns.0.y) / s,
                    z: (rotPart.columns.0.z + rotPart.columns.2.x) / s,
                    w: (rotPart.columns.2.y - rotPart.columns.1.z) / s
                )
            } else if maxDiag == rotPart.columns.1.y {
                let s = sqrt(1 + rotPart.columns.1.y - rotPart.columns.0.x - rotPart.columns.2.z) * 2
                orientation = Quaternion(
                    x: (rotPart.columns.1.x + rotPart.columns.0.y) / s,
                    y: s / 4,
                    z: (rotPart.columns.2.y + rotPart.columns.1.z) / s,
                    w: (rotPart.columns.0.z - rotPart.columns.2.x) / s
                )
            } else {
                let s = sqrt(1 + rotPart.columns.2.z - rotPart.columns.0.x - rotPart.columns.1.y) * 2
                orientation = Quaternion(
                    x: (rotPart.columns.0.z + rotPart.columns.2.x) / s,
                    y: (rotPart.columns.2.y + rotPart.columns.1.z) / s,
                    z: s / 4,
                    w: (rotPart.columns.1.x - rotPart.columns.0.y) / s
                )
            }
        }
    }

    func flyTo(target: SIMD3<Double>, duration: Double) {
        flyStartPos = position
        flyStartOrientation = orientation
        flyTarget = target
        flyDuration = duration
        flyElapsed = 0
    }

    func updateFly(dt: Double) -> Bool {
        guard let start = flyStartPos,
              let target = flyTarget else { return false }
        flyElapsed += dt
        let t = Float(min(flyElapsed / flyDuration, 1.0))
        let eased = t * t * (3 - 2 * t)

        let distance = length(target - start)
        if distance < 1.0 {
            position = start + (target - start) * Double(eased)
        } else {
            let mid = (start + target) / 2
            let direction = normalize(target - start)
            let perpendicular = simd_cross(direction, SIMD3<Double>(0, 1, 0))
            let arcHeight = distance * 0.3
            let arcMid = mid + perpendicular * arcHeight

            let oneMinusT = 1.0 - Double(eased)
            position = oneMinusT * oneMinusT * start +
                       2.0 * oneMinusT * Double(eased) * arcMid +
                       Double(eased) * Double(eased) * target
        }

        let lookAheadT = Float(min((flyElapsed + 0.05 * flyDuration) / flyDuration, 1.0))
        let lookAheadEased = lookAheadT * lookAheadT * (3 - 2 * lookAheadT)
        var lookAheadPos: SIMD3<Double>
        if distance < 1.0 {
            lookAheadPos = start + (target - start) * Double(lookAheadEased)
        } else {
            let mid = (start + target) / 2
            let direction = normalize(target - start)
            let perpendicular = simd_cross(direction, SIMD3<Double>(0, 1, 0))
            let arcHeight = distance * 0.3
            let arcMid = mid + perpendicular * arcHeight

            let oneMinusT = 1.0 - Double(lookAheadEased)
            lookAheadPos = oneMinusT * oneMinusT * start +
                           2.0 * oneMinusT * Double(lookAheadEased) * arcMid +
                           Double(lookAheadEased) * Double(lookAheadEased) * target
        }
        lookAt(target: lookAheadPos)

        if t >= 1.0 {
            flyStartPos = nil
            flyTarget = nil
            flyStartOrientation = nil
            return true
        }
        return false
    }

    func updateExposure(nearSun: Bool, distance: Double) {
        if nearSun {
            let minExposure: Float = 1.0 / 256.0
            let maxDim: Float = 1.0 / 4000.0
            let factor = Float(distance) / 1.496e11
            exposure = max(minExposure, maxDim / max(factor, 0.001))
        } else {
            exposure = 1.0
        }
    }
}