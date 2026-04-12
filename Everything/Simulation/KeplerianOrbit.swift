import Foundation
import simd

struct OrbitalElements {
    let semiMajorAxis: Double // AU
    let eccentricity: Double
    let inclination: Double // rad
    let longitudeOfAscendingNode: Double // rad
    let argumentOfPeriapsis: Double // rad
    let meanAnomalyAtEpoch: Double // rad
    let epoch: Double // Julian date
    var mu: Double = 1.32712440018e20 // GM_sun in m³/s²
    
    var orbitalPeriod: Double {
        let aMeters = semiMajorAxis * 1.495978707e11
        return 2.0 * .pi * sqrt(pow(aMeters, 3) / mu)
    }
    
    var aphelion: Double { return semiMajorAxis * (1.0 + eccentricity) }
    var perihelion: Double { return semiMajorAxis * (1.0 - eccentricity) }
}

class KeplerianOrbit {
    
    func solveKeplerEquation(M: Double, e: Double, tolerance: Double = 1e-10) -> Double {
        var E = M + e * sin(M) + 0.5 * e * e * sin(2.0 * M)
        for _ in 0..<50 {
            let num = E - e * sin(E) - M
            let den = 1.0 - e * cos(E)
            let E_next = E - num / den
            if abs(E_next - E) < tolerance { return E_next }
            E = E_next
        }
        return E
    }
    
    func position(elements: OrbitalElements, at julianDate: Double) -> SIMD3<Double> {
        let nStr = 2.0 * .pi / (elements.orbitalPeriod / 86400.0) // rad/day approx if not using exact
        let a_meters = elements.semiMajorAxis * 1.495978707e11
        let n = sqrt(elements.mu / pow(a_meters, 3)) // mean motion in rad/s
        let t_diff_s = (julianDate - elements.epoch) * 86400.0
        
        var M = elements.meanAnomalyAtEpoch + n * t_diff_s
        M = M.truncatingRemainder(dividingBy: 2.0 * .pi)
        if M < 0 { M += 2.0 * .pi }
        
        let e = elements.eccentricity
        let E = solveKeplerEquation(M: M, e: e)
        
        let nu = 2.0 * atan2(sqrt(1.0 + e) * sin(E / 2.0), sqrt(1.0 - e) * cos(E / 2.0))
        let r = elements.semiMajorAxis * (1.0 - e * cos(E)) // in AU
        
        // Perifocal
        let px = r * cos(nu)
        let py = r * sin(nu)
        let pPos = SIMD3<Double>(px, py, 0)
        
        // Rotation
        let Omega = elements.longitudeOfAscendingNode
        let omega = elements.argumentOfPeriapsis
        let i = elements.inclination
        
        let r_z_w = simd_double3x3(
            SIMD3<Double>(cos(-omega), sin(-omega), 0),
            SIMD3<Double>(-sin(-omega), cos(-omega), 0),
            SIMD3<Double>(0, 0, 1)
        )
        
        let r_x_i = simd_double3x3(
            SIMD3<Double>(1, 0, 0),
            SIMD3<Double>(0, cos(-i), sin(-i)),
            SIMD3<Double>(0, -sin(-i), cos(-i))
        )
        
        let r_z_O = simd_double3x3(
            SIMD3<Double>(cos(-Omega), sin(-Omega), 0),
            SIMD3<Double>(-sin(-Omega), cos(-Omega), 0),
            SIMD3<Double>(0, 0, 1)
        )
        
        let R = r_z_O * r_x_i * r_z_w
        let finalPosAU = R * pPos
        
        return finalPosAU * 1.495978707e11 // meters
    }
    
    func velocity(elements: OrbitalElements, at julianDate: Double) -> SIMD3<Double> {
        let a = elements.semiMajorAxis * 1.495978707e11
        let e = elements.eccentricity
        let i = elements.inclination
        let omega = elements.longitudeOfAscendingNode
        let w = elements.argumentOfPeriapsis
        let M0 = elements.meanAnomalyAtEpoch
        let T0 = elements.epoch
        let mu = elements.mu
        
        let n = sqrt(mu / pow(a, 3))
        let t = (julianDate - T0) * 86400.0
        let M = M0 + n * t
        let M_ecc = solveKeplerEquation(M: M.truncatingRemainder(dividingBy: 2.0 * .pi), e: e)
        
        let nu = 2.0 * atan2(sqrt(1.0 + e) * sin(M_ecc / 2.0), sqrt(1.0 - e) * cos(M_ecc / 2.0))
        
        let r = a * (1.0 - e * cos(M_ecc))
        let v_r = sqrt(mu / a) * e * sin(nu)
        let v_t = sqrt(mu / a) * (1.0 + e * cos(nu))
        
        let vp_x = v_r * cos(nu) - v_t * sin(nu)
        let vp_y = v_r * sin(nu) + v_t * cos(nu)
        
        let cosO = cos(omega), sinO = sin(omega)
        let cosi = cos(i), sini = sin(i)
        let cosw = cos(w), sinw = sin(w)
        
        let x = (cosO * cosw - sinO * sinw * cosi) * vp_x + (-cosO * sinw - sinO * cosw * cosi) * vp_y
        let y = (sinO * cosw + cosO * sinw * cosi) * vp_x + (-sinO * sinw + cosO * cosw * cosi) * vp_y
        let z = (sinw * sini) * vp_x + (cosw * sini) * vp_y
        
        return SIMD3<Double>(x, y, z)
    }
    
    func orbitPath(elements: OrbitalElements, numPoints: Int = 720) -> [SIMD3<Double>] {
        var pts: [SIMD3<Double>] = []
        let E_step = 2.0 * .pi / Double(numPoints)
        let e = elements.eccentricity
        let a = elements.semiMajorAxis
        
        let Omega = elements.longitudeOfAscendingNode
        let omega = elements.argumentOfPeriapsis
        let i = elements.inclination
        
        let R = simd_double3x3(
            SIMD3<Double>(cos(-Omega), sin(-Omega), 0),
            SIMD3<Double>(-sin(-Omega), cos(-Omega), 0),
            SIMD3<Double>(0, 0, 1)
        ) * simd_double3x3(
            SIMD3<Double>(1, 0, 0),
            SIMD3<Double>(0, cos(-i), sin(-i)),
            SIMD3<Double>(0, -sin(-i), cos(-i))
        ) * simd_double3x3(
            SIMD3<Double>(cos(-omega), sin(-omega), 0),
            SIMD3<Double>(-sin(-omega), cos(-omega), 0),
            SIMD3<Double>(0, 0, 1)
        )
        
        for p in 0..<numPoints {
            let E = Double(p) * E_step
            let nu = 2.0 * atan2(sqrt(1.0 + e) * sin(E / 2.0), sqrt(1.0 - e) * cos(E / 2.0))
            let r = a * (1.0 - e * cos(E))
            let pPos = SIMD3<Double>(r * cos(nu), r * sin(nu), 0)
            let finalPosMeters = (R * pPos) * 1.495978707e11
            pts.append(finalPosMeters)
        }
        return pts
    }
    
    static let jupiter = OrbitalElements(
        semiMajorAxis: 5.20336,
        eccentricity: 0.04839,
        inclination: 1.303 * .pi/180.0,
        longitudeOfAscendingNode: 100.464 * .pi/180.0,
        argumentOfPeriapsis: 273.867 * .pi/180.0,
        meanAnomalyAtEpoch: 20.020 * .pi/180.0,
        epoch: 2451545.0
    )
    
    static let allPlanets: [OrbitalElements] = [
        OrbitalElements(semiMajorAxis: 0.38710, eccentricity: 0.20563, inclination: 7.005 * .pi/180.0, longitudeOfAscendingNode: 48.331 * .pi/180.0, argumentOfPeriapsis: 29.124 * .pi/180.0, meanAnomalyAtEpoch: 174.796 * .pi/180.0, epoch: 2451545.0),
        OrbitalElements(semiMajorAxis: 0.72333, eccentricity: 0.00677, inclination: 3.395 * .pi/180.0, longitudeOfAscendingNode: 76.680 * .pi/180.0, argumentOfPeriapsis: 54.884 * .pi/180.0, meanAnomalyAtEpoch: 50.416 * .pi/180.0, epoch: 2451545.0),
        OrbitalElements(semiMajorAxis: 1.00000, eccentricity: 0.01671, inclination: 0.000, longitudeOfAscendingNode: -11.260 * .pi/180.0, argumentOfPeriapsis: 114.208 * .pi/180.0, meanAnomalyAtEpoch: 358.617 * .pi/180.0, epoch: 2451545.0),
        OrbitalElements(semiMajorAxis: 1.52366, eccentricity: 0.09341, inclination: 1.850 * .pi/180.0, longitudeOfAscendingNode: 49.558 * .pi/180.0, argumentOfPeriapsis: 286.502 * .pi/180.0, meanAnomalyAtEpoch: 19.373 * .pi/180.0, epoch: 2451545.0),
        KeplerianOrbit.jupiter,
        OrbitalElements(semiMajorAxis: 9.53707, eccentricity: 0.05415, inclination: 2.489 * .pi/180.0, longitudeOfAscendingNode: 113.665 * .pi/180.0, argumentOfPeriapsis: 339.391 * .pi/180.0, meanAnomalyAtEpoch: 317.021 * .pi/180.0, epoch: 2451545.0),
        OrbitalElements(semiMajorAxis: 19.1913, eccentricity: 0.04717, inclination: 0.773 * .pi/180.0, longitudeOfAscendingNode: 74.006 * .pi/180.0, argumentOfPeriapsis: 96.999 * .pi/180.0, meanAnomalyAtEpoch: 142.239 * .pi/180.0, epoch: 2451545.0),
        OrbitalElements(semiMajorAxis: 30.0690, eccentricity: 0.00859, inclination: 1.770 * .pi/180.0, longitudeOfAscendingNode: 131.784 * .pi/180.0, argumentOfPeriapsis: 276.340 * .pi/180.0, meanAnomalyAtEpoch: 256.228 * .pi/180.0, epoch: 2451545.0),
        OrbitalElements(semiMajorAxis: 39.4817, eccentricity: 0.24882, inclination: 17.142 * .pi/180.0, longitudeOfAscendingNode: 110.299 * .pi/180.0, argumentOfPeriapsis: 113.834 * .pi/180.0, meanAnomalyAtEpoch: 14.862 * .pi/180.0, epoch: 2451545.0)
    ]
}
