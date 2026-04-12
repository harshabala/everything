import Foundation
import simd

enum CoordinateUtils {
    static func raDecToCartesian(ra: Double, dec: Double, distance: Double) -> SIMD3<Double> {
        let raRad = ra * 15.0 * .pi / 180.0
        let decRad = dec * .pi / 180.0
        let x = distance * cos(decRad) * cos(raRad)
        let y = distance * cos(decRad) * sin(raRad)
        let z = distance * sin(decRad)
        return SIMD3<Double>(x, y, z)
    }

    static func cartesianToRaDec(_ pos: SIMD3<Double>) -> (ra: Double, dec: Double, distance: Double) {
        let dist = length(pos)
        guard dist > 0 else { return (0, 0, 0) }
        var raRad = atan2(pos.y, pos.x)
        if raRad < 0 { raRad += 2 * .pi }
        let ra = raRad * 180.0 / (.pi * 15.0)
        let decRad = asin(pos.z / dist)
        let dec = decRad * 180.0 / .pi
        return (ra, dec, dist)
    }

    static func eclipticToEquatorial(_ ecl: SIMD3<Double>, obliquity: Double = 23.439281 * .pi / 180) -> SIMD3<Double> {
        let cosE = cos(obliquity)
        let sinE = sin(obliquity)
        let x = ecl.x
        let y = ecl.y * cosE - ecl.z * sinE
        let z = ecl.y * sinE + ecl.z * cosE
        return SIMD3<Double>(x, y, z)
    }

    static func equatorialToEcliptic(_ eq: SIMD3<Double>, obliquity: Double = 23.439281 * .pi / 180) -> SIMD3<Double> {
        let cosE = cos(obliquity)
        let sinE = sin(obliquity)
        let x = eq.x
        let y = eq.y * cosE + eq.z * sinE
        let z = -eq.y * sinE + eq.z * cosE
        return SIMD3<Double>(x, y, z)
    }

    static func equatorialToGalactic(_ eq: SIMD3<Double>) -> SIMD3<Double> {
        let r_mat = simd_double3x3(
            SIMD3<Double>(-0.054876, -0.873437, -0.483835),
            SIMD3<Double>(0.494109, -0.444830, 0.746982),
            SIMD3<Double>(-0.867666, -0.198076, 0.455984)
        )
        return r_mat * eq
    }

    static func galacticToEquatorial(_ gal: SIMD3<Double>) -> SIMD3<Double> {
        let r_mat = simd_double3x3(
            SIMD3<Double>(-0.054876, 0.494109, -0.867666),
            SIMD3<Double>(-0.873437, -0.444830, -0.198076),
            SIMD3<Double>(-0.483835, 0.746982, 0.455984)
        )
        return r_mat * gal
    }

    static func eciToEcef(_ eci: SIMD3<Double>, gmst: Double) -> SIMD3<Double> {
        let theta = gmst * .pi / 180.0
        let c = cos(theta)
        let s = sin(theta)
        return SIMD3<Double>(
            eci.x * c + eci.y * s,
            -eci.x * s + eci.y * c,
            eci.z
        )
    }

    static func ecefToGeodetic(_ ecef: SIMD3<Double>) -> (lat: Double, lon: Double, altM: Double) {
        let a = 6378137.0
        let b = 6356752.3142
        let e2 = 1.0 - (b * b) / (a * a)
        let p = sqrt(ecef.x * ecef.x + ecef.y * ecef.y)
        var lat = atan2(ecef.z, p * (1 - e2))
        var alt = 0.0
        
        for _ in 0..<5 {
            let sinLat = sin(lat)
            let N_i = a / sqrt(1 - e2 * sinLat * sinLat)
            alt = p / cos(lat) - N_i
            lat = atan2(ecef.z, p * (1.0 - e2 * N_i / (N_i + alt)))
        }
        let lon = atan2(ecef.y, ecef.x)
        return (lat * 180.0 / .pi, lon * 180.0 / .pi, alt)
    }

    static func geodeticToEcef(lat: Double, lon: Double, altM: Double) -> SIMD3<Double> {
        let a = 6378137.0
        let e2 = 6.69437999014e-3
        let latRad = lat * .pi / 180.0
        let lonRad = lon * .pi / 180.0
        let sLat = sin(latRad)
        let cLat = cos(latRad)
        let N = a / sqrt(1 - e2 * sLat * sLat)
        let x = (N + altM) * cLat * cos(lonRad)
        let y = (N + altM) * cLat * sin(lonRad)
        let z = (N * (1 - e2) + altM) * sLat
        return SIMD3<Double>(x, y, z)
    }

    static func julianDate(from date: Date) -> Double {
        return (date.timeIntervalSince1970 / 86400.0) + 2440587.5
    }

    static func date(from julianDate: Double) -> Date {
        let ti = (julianDate - 2440587.5) * 86400.0
        return Date(timeIntervalSince1970: ti)
    }

    static func gmst(julianDate: Double) -> Double {
        var theta = 280.46061837 + 360.98564736629 * (julianDate - 2451545.0)
        theta = theta.truncatingRemainder(dividingBy: 360.0)
        if theta < 0 { theta += 360.0 }
        return theta
    }

    static func lstToRa(lst: Double, longitude: Double) -> Double {
        var lstDeg = lst + longitude
        lstDeg = lstDeg.truncatingRemainder(dividingBy: 360.0)
        if lstDeg < 0 { lstDeg += 360.0 }
        return lstDeg / 15.0
    }

    static func angularSeparation(ra1: Double, dec1: Double, ra2: Double, dec2: Double) -> Double {
        let r1 = ra1 * 15.0 * .pi / 180.0
        let d1 = dec1 * .pi / 180.0
        let r2 = ra2 * 15.0 * .pi / 180.0
        let d2 = dec2 * .pi / 180.0
        let term1 = sin((d2 - d1) / 2.0)
        let term2 = sin((r2 - r1) / 2.0)
        let a = term1 * term1 + cos(d1) * cos(d2) * term2 * term2
        let c = 2.0 * atan2(sqrt(a), max(0, sqrt(1 - a)))
        return c * 180.0 / .pi
    }

    static func altAz(ra: Double, dec: Double, latitude: Double, longitude: Double, date: Date) -> (altitude: Double, azimuth: Double) {
        let jd = julianDate(from: date)
        let gst = gmst(julianDate: jd)
        let lst = gst + longitude
        let lha = lst - ra * 15.0
        
        let lhaRad = lha * .pi / 180.0
        let latRad = latitude * .pi / 180.0
        let decRad = dec * .pi / 180.0
        
        let sinAlt = sin(decRad) * sin(latRad) + cos(decRad) * cos(latRad) * cos(lhaRad)
        let altRad = asin(sinAlt)
        
        let cosAzy = sin(decRad) - sin(latRad) * sinAlt
        let cosAz = cosAzy / (cos(latRad) * cos(altRad))
        var azRad = acos(max(-1.0, min(1.0, cosAz)))
        if sin(lhaRad) > 0 { azRad = 2 * .pi - azRad }
        
        return (altRad * 180.0 / .pi, azRad * 180.0 / .pi)
    }
}
