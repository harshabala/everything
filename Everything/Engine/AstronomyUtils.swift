import Foundation
import simd

enum AstronomyUtils {
    static func apparentMagnitude(absoluteMag: Double, distanceParsecs: Double) -> Double {
        guard distanceParsecs > 0 else { return absoluteMag }
        return absoluteMag + 5 * log10(distanceParsecs / 10.0)
    }

    static func distanceModulus(distanceParsecs: Double) -> Double {
        guard distanceParsecs > 0 else { return 0 }
        return 5 * log10(distanceParsecs / 10.0)
    }

    static func parsecToLightYears(_ pc: Double) -> Double {
        return pc * 3.26156
    }

    static func auToMeters(_ au: Double) -> Double {
        return au * 1.495978707e11
    }

    static func lightYearToMeters(_ ly: Double) -> Double {
        return ly * 9.4607304725808e15
    }

    static func parsecToMeters(_ pc: Double) -> Double {
        return pc * 3.085677581e16
    }

    static func solarRadiiToMeters(_ r: Double) -> Double {
        return r * 6.957e8
    }

    static func metersToAU(_ m: Double) -> Double {
        return m / 1.495978707e11
    }

    static func metersToLightYears(_ m: Double) -> Double {
        return m / 9.4607304725808e15
    }

    static func metersToLightSeconds(_ m: Double) -> Double {
        return m / 299792458.0
    }

    static func surfaceGravity(mass: Double, radius: Double) -> Double {
        let G = 6.67430e-11
        guard radius > 0 else { return 0 }
        return (G * mass) / (radius * radius)
    }

    static func escapeVelocity(mass: Double, radius: Double) -> Double {
        let G = 6.67430e-11
        guard radius > 0 else { return 0 }
        return sqrt(2 * G * mass / radius)
    }

    static func schwarzschildRadius(mass: Double) -> Double {
        let G = 6.67430e-11
        let c = 299792458.0
        return 2 * G * mass / (c * c)
    }

    static func orbitalVelocity(mass: Double, radius: Double) -> Double {
        let G = 6.67430e-11
        guard radius > 0 else { return 0 }
        return sqrt(G * mass / radius)
    }

    static func syntheticColor(temperature: Double) -> SIMD4<Float> {
        if temperature < 3500 {
            return SIMD4<Float>(1.0, 0.3, 0.1, 1.0)
        } else if temperature < 5000 {
            return SIMD4<Float>(1.0, 0.8, 0.4, 1.0)
        } else if temperature < 6000 {
            return SIMD4<Float>(1.0, 1.0, 0.9, 1.0)
        } else if temperature < 8000 {
            return SIMD4<Float>(1.0, 1.0, 1.0, 1.0)
        } else if temperature < 12000 {
            return SIMD4<Float>(0.8, 0.9, 1.0, 1.0)
        } else {
            return SIMD4<Float>(0.5, 0.7, 1.0, 1.0)
        }
    }
}
