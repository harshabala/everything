import Foundation
import simd

extension float4x4 {
    static func perspective(fovRadians: Float, aspect: Float, near: Float, far: Float) -> float4x4 {
        let ys = 1 / tan(fovRadians * 0.5)
        let xs = ys / aspect
        let zs = far / (near - far)
        return float4x4(
            SIMD4<Float>(xs, 0, 0, 0),
            SIMD4<Float>(0, ys, 0, 0),
            SIMD4<Float>(0, 0, zs, -1),
            SIMD4<Float>(0, 0, near * zs, 0)
        )
    }

    static func logarithmicPerspective(fovRadians: Float, aspect: Float, near: Float, far: Float, C: Float = 1.0) -> float4x4 {
        let ys = 1 / tan(fovRadians * 0.5)
        let xs = ys / aspect
        let logCfar = log(C * far + 1)
        let logCnear = log(C * near + 1)
        let zScale = 1 / (logCfar - logCnear)
        let zOffset = -logCnear * zScale
        return float4x4(
            SIMD4<Float>(xs, 0, 0, 0),
            SIMD4<Float>(0, ys, 0, 0),
            SIMD4<Float>(0, 0, zScale, zOffset),
            SIMD4<Float>(0, 0, 1, 0)
        )
    }

    static func lookAt(eye: SIMD3<Float>, center: SIMD3<Float>, up: SIMD3<Float>) -> float4x4 {
        let f = normalize(center - eye)
        let s = normalize(cross(f, up))
        let u = cross(s, f)
        return float4x4(
            SIMD4<Float>(s.x, u.x, -f.x, 0),
            SIMD4<Float>(s.y, u.y, -f.y, 0),
            SIMD4<Float>(s.z, u.z, -f.z, 0),
            SIMD4<Float>(-dot(s, eye), -dot(u, eye), dot(f, eye), 1)
        )
    }

    static func translation(_ t: SIMD3<Float>) -> float4x4 {
        return float4x4(
            SIMD4<Float>(1, 0, 0, 0),
            SIMD4<Float>(0, 1, 0, 0),
            SIMD4<Float>(0, 0, 1, 0),
            SIMD4<Float>(t.x, t.y, t.z, 1)
        )
    }

    static func rotation(angle: Float, axis: SIMD3<Float>) -> float4x4 {
        let a = normalize(axis)
        let c = cos(angle)
        let s = sin(angle)
        let t = 1 - c
        let x = a.x, y = a.y, z = a.z
        return float4x4(
            SIMD4<Float>(t*x*x + c, t*x*y - s*z, t*x*z + s*y, 0),
            SIMD4<Float>(t*x*y + s*z, t*y*y + c, t*y*z - s*x, 0),
            SIMD4<Float>(t*x*z - s*y, t*y*z + s*x, t*z*z + c, 0),
            SIMD4<Float>(0, 0, 0, 1)
        )
    }

    static func scale(_ s: SIMD3<Float>) -> float4x4 {
        return float4x4(
            SIMD4<Float>(s.x, 0, 0, 0),
            SIMD4<Float>(0, s.y, 0, 0),
            SIMD4<Float>(0, 0, s.z, 0),
            SIMD4<Float>(0, 0, 0, 1)
        )
    }

    static func identity() -> float4x4 {
        return float4x4(diagonal: SIMD4<Float>(1, 1, 1, 1))
    }
}

struct Quaternion {
    var x: Float
    var y: Float
    var z: Float
    var w: Float

    init(x: Float = 0, y: Float = 0, z: Float = 0, w: Float = 1) {
        self.x = x
        self.y = y
        self.z = z
        self.w = w
    }

    init(angle: Float, axis: SIMD3<Float>) {
        let halfAngle = angle * 0.5
        let s = sin(halfAngle)
        let n = normalize(axis)
        self.x = n.x * s
        self.y = n.y * s
        self.z = n.z * s
        self.w = cos(halfAngle)
    }

    func toMatrix() -> float4x4 {
        let xx = x * x, yy = y * y, zz = z * z
        let xy = x * y, xz = x * z, yz = y * z
        let wx = w * x, wy = w * y, wz = w * z
        return float4x4(
            SIMD4<Float>(1 - 2*(yy + zz), 2*(xy - wz), 2*(xz + wy), 0),
            SIMD4<Float>(2*(xy + wz), 1 - 2*(xx + zz), 2*(yz - wx), 0),
            SIMD4<Float>(2*(xz - wy), 2*(yz + wx), 1 - 2*(xx + yy), 0),
            SIMD4<Float>(0, 0, 0, 1)
        )
    }

    static func slerp(_ q1: Quaternion, _ q2: Quaternion, t: Float) -> Quaternion {
        var dot = q1.x * q2.x + q1.y * q2.y + q1.z * q2.z + q1.w * q2.w
        var q2n = q2
        if dot < 0 {
            dot = -dot
            q2n = Quaternion(x: -q2.x, y: -q2.y, z: -q2.z, w: -q2.w)
        }
        if dot > 0.9995 {
            let ix = q1.x + t * (q2n.x - q1.x)
            let iy = q1.y + t * (q2n.y - q1.y)
            let iz = q1.z + t * (q2n.z - q1.z)
            let iw = q1.w + t * (q2n.w - q1.w)
            let len = sqrt(ix*ix + iy*iy + iz*iz + iw*iw)
            return Quaternion(x: ix/len, y: iy/len, z: iz/len, w: iw/len)
        }
        let theta0 = acos(dot)
        let theta = theta0 * t
        let sinTheta = sin(theta)
        let sinTheta0 = sin(theta0)
        let s1 = cos(theta) - dot * sinTheta / sinTheta0
        let s2 = sinTheta / sinTheta0
        return Quaternion(
            x: s1 * q1.x + s2 * q2n.x,
            y: s1 * q1.y + s2 * q2n.y,
            z: s1 * q1.z + s2 * q2n.z,
            w: s1 * q1.w + s2 * q2n.w
        )
    }

    static func * (q1: Quaternion, q2: Quaternion) -> Quaternion {
        return Quaternion(
            x: q1.w * q2.x + q1.x * q2.w + q1.y * q2.z - q1.z * q2.y,
            y: q1.w * q2.y - q1.x * q2.z + q1.y * q2.w + q1.z * q2.x,
            z: q1.w * q2.z + q1.x * q2.y - q1.y * q2.x + q1.z * q2.w,
            w: q1.w * q2.w - q1.x * q2.x - q1.y * q2.y - q1.z * q2.z
        )
    }
}

func blackbodyColor(temperature: Float) -> SIMD4<Float> {
    let t = max(1000, min(40000, temperature)) / 100.0
    var r: Float
    if t <= 66 {
        r = 1.0
    } else {
        r = 329.698727446 * pow(t - 60, -0.1332047592)
        r = max(0, min(1, r / 255.0))
    }
    var g: Float
    if t <= 66 {
        g = 99.4708025861 * log(t) - 161.1195681661
        g = max(0, min(1, g / 255.0))
    } else {
        g = 288.1221695283 * pow(t - 60, -0.0755148492)
        g = max(0, min(1, g / 255.0))
    }
    var b: Float
    if t >= 66 {
        b = 1.0
    } else if t <= 19 {
        b = 0.0
    } else {
        b = 138.5177312231 * log(t - 10) - 305.0447927307
        b = max(0, min(1, b / 255.0))
    }
    return SIMD4<Float>(r, g, b, 1.0)
}

func apparentMagnitudeToSize(magnitude: Float, distance: Float) -> Float {
    let baseSize: Float = 2.0
    return baseSize * pow(10.0, -0.4 * magnitude) * max(distance, 1.0)
}

func parsecToMeters(_ pc: Float) -> Float {
    return pc * 3.0857e16
}

func auToMeters(_ au: Float) -> Float {
    return au * 1.496e11
}

func lightYearToMeters(_ ly: Float) -> Float {
    return ly * 9.461e15
}