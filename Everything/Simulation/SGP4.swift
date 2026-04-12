import Foundation
import simd

struct SGP4State {
    let tle: TLERecord
    let aodp: Double
    let cosio: Double
    let sinio: Double
    let omgdot: Double
    let xnodot: Double
    let xmdot: Double
    let isimp: Int
    let aycof: Double
    let xlcpf: Double
    let xlcof: Double
    let xmcof: Double
    let delmo: Double
    let sinmo: Double
    let t2cof: Double
    let t3cof: Double
    let t4cof: Double
    let t5cof: Double
    let omgcof: Double
}

class SGP4Propagator {
    private let mu = 398600.4418
    private let earthRadius = 6378.137
    private let j2 = 1.08263e-3
    private let j3 = -2.53881e-6
    private let j4 = -1.65597e-6
    private let xke = 0.0743669161 // 60.0 / sqrt(earthRadius^3 / mu)
    
    private let _twopi = .pi * 2.0
    
    func initialize(tle: TLERecord) -> SGP4State {
        let no = tle.meanMotion * _twopi / 1440.0 // rad/min
        let bstar = tle.bstar
        let ecco = tle.eccentricity
        let inclo = tle.inclination * .pi / 180.0
        
        let a1 = pow(xke / no, 2.0/3.0)
        let cosio = cos(inclo)
        let sinio = sin(inclo)
        let theta2 = cosio * cosio
        let x3thm1 = 3.0 * theta2 - 1.0
        let eosq = ecco * ecco
        let betao2 = 1.0 - eosq
        let betao = sqrt(betao2)
        
        let del1 = 1.5 * j2 * xke * xke * x3thm1 / (a1 * a1 * betao * betao2)
        let ao = a1 * (1.0 - del1 * (0.5 * (1.0 / 3.0) + del1 * (1.0 + 134.0 / 81.0 * del1)))
        let delo = 1.5 * j2 * xke * xke * x3thm1 / (ao * ao * betao * betao2)
        let xnodp = no / (1.0 + delo)
        let aodp = ao / (1.0 - delo)
        
        let isimp = (aodp * (1.0 - ecco) / earthRadius) < (220.0 / earthRadius + 1.0) ? 1 : 0
        
        let s4 = 78.0 / earthRadius + 1.0
        let qoms2t = pow(((120.0 - 78.0) / earthRadius), 4.0)
        
        let pinvsq = 1.0 / (aodp * aodp * betao2 * betao2)
        let tsi = 1.0 / (aodp - s4)
        let eta = aodp * ecco * tsi
        let etasq = eta * eta
        let eeta = ecco * eta
        let psisq = abs(1.0 - etasq)
        let coef = qoms2t * pow(tsi, 4.0)
        let coef1 = coef / pow(psisq, 3.5)
        let c2 = coef1 * xnodp * (aodp * (1.0 + 1.5 * etasq + eeta * (4.0 + etasq)) + 0.375 * j2 * tsi / psisq * x3thm1 * (8.0 + 3.0 * etasq * (8.0 + etasq)))
        
        var x1mth2 = 1.0 - theta2
        let c1 = bstar * c2
        var c3 = 0.0, c4 = 0.0, c5 = 0.0
        if isimp == 0 {
            c3 = coef * tsi / c2 * xnodp * aodp * sinio * (1.0 - ecco * cos(tle.argPerigee * .pi / 180.0))
            c4 = 2.0 * xnodp * coef1 * aodp * betao2 * (eta * (2.0 + 0.5 * etasq) + ecco * (0.5 + 2.0 * etasq) - 2.0 * j2 * tsi / (aodp * psisq) * (-3.0 * x3thm1 * (1.0 - 2.0 * eeta + etasq * (1.5 - 0.5 * eeta)) + 0.75 * x1mth2 * (2.0 * etasq - eeta * (1.0 + etasq)) * cos(2.0 * tle.argPerigee * .pi / 180.0)))
            c5 = 2.0 * coef1 * aodp * betao2 * (1.0 + 2.75 * (etasq + eeta) + eeta * etasq)
        }
        
        let omgdot = -0.5 * j2 * pinvsq * xnodp * (5.0 * theta2 - 1.0)
        let x1m5th = 1.0 - 5.0 * theta2
        let xnodot = -1.5 * j2 * pinvsq * xnodp * cosio
        let xmdot = xnodp - 1.5 * j2 * pinvsq * xnodp * sqrt(betao2) * x3thm1
        
        return SGP4State(
            tle: tle, aodp: aodp, cosio: cosio, sinio: sinio,
            omgdot: omgdot, xnodot: xnodot, xmdot: xmdot, isimp: isimp,
            aycof: 0.0, xlcpf: 0.0, xlcof: 0.0, xmcof: 0.0,
            delmo: 0.0, sinmo: 0.0, t2cof: 1.5 * c1, t3cof: c3, t4cof: c4, t5cof: c5,
            omgcof: bstar * c3 * cos(tle.argPerigee * .pi / 180.0)
        )
    }
    
    func propagate(state: SGP4State, tle: TLERecord, minutesSinceEpoch tsince: Double) -> (position: SIMD3<Double>, velocity: SIMD3<Double>)? {
        let xno = tle.meanMotion * _twopi / 1440.0
        let ecco = tle.eccentricity
        let mo = tle.meanAnomaly * .pi / 180.0
        let omegao = tle.raan * .pi / 180.0
        let argpo = tle.argPerigee * .pi / 180.0
        
        let xmdf = mo + state.xmdot * tsince
        var omgadf = argpo + state.omgdot * tsince
        let xnodf = omegao + state.xnodot * tsince
        
        var tsq = tsince * tsince
        let tempa = 1.0 - state.t2cof * tsq
        var e = ecco - state.aycof * tsince
        var a = state.aodp * tempa
        
        // Simplified Kepler solving
        var m = xmdf.truncatingRemainder(dividingBy: _twopi)
        if m < 0 { m += _twopi }
        
        var u = m
        var sine = 0.0
        var cose = 0.0
        for _ in 0..<10 {
            sine = sin(u)
            cose = cos(u)
            let f = u - e * sine - m
            let df = 1.0 - e * cose
            let du = -f / df
            u += du
            if abs(du) < 1e-8 { break }
        }
        
        let ecose = e * cose
        let esine = e * sine
        let elsq = e * e
        let pl = a * (1.0 - elsq) // parameter
        var r = a * (1.0 - ecose) // radius
        
        let rdot = xke * sqrt(a) * esine / r
        let rfdot = xke * sqrt(pl) / r
        
        let cosu = (cose - e) / (1.0 - ecose)
        let sinu = sqrt(1.0 - elsq) * sine / (1.0 - ecose)
        let u2 = atan2(sinu, cosu) + omgadf
        
        let snu2 = sin(u2)
        let csu2 = cos(u2)
        let sn2u2 = 2.0 * snu2 * csu2
        let cs2u2 = 2.0 * csu2 * csu2 - 1.0
        
        // Final position ECI
        let ux = r * (csu2 * cos(xnodf) - snu2 * state.cosio * sin(xnodf))
        let uy = r * (csu2 * sin(xnodf) + snu2 * state.cosio * cos(xnodf))
        let uz = r * (snu2 * state.sinio)
        
        // Velocity ECI
        let vx = (rdot * ux / r) + rfdot * (-snu2 * cos(xnodf) - csu2 * state.cosio * sin(xnodf))
        let vy = (rdot * uy / r) + rfdot * (-snu2 * sin(xnodf) + csu2 * state.cosio * cos(xnodf))
        let vz = (rdot * uz / r) + rfdot * (csu2 * state.sinio)
        
        return (SIMD3<Double>(ux * earthRadius, uy * earthRadius, uz * earthRadius),
                SIMD3<Double>(vx * earthRadius * 60, vy * earthRadius * 60, vz * earthRadius * 60))
    }
    
    func propagate(tle: TLERecord, at date: Date) -> (position: SIMD3<Double>, velocity: SIMD3<Double>)? {
        let state = initialize(tle: tle)
        let tsince = date.timeIntervalSince(tle.epoch) / 60.0
        return propagate(state: state, tle: tle, minutesSinceEpoch: tsince)
    }
    
    func julianDate(from date: Date) -> Double {
        return CoordinateUtils.julianDate(from: date)
    }
    
    func computeGMST(julianDate: Double) -> Double {
        return CoordinateUtils.gmst(julianDate: julianDate)
    }
    
    func eciToEcef(eciPos: SIMD3<Double>, at date: Date) -> SIMD3<Double> {
        let jd = julianDate(from: date)
        let gmst = computeGMST(julianDate: jd)
        return CoordinateUtils.eciToEcef(eciPos, gmst: gmst)
    }
    
    func eciToGeodetic(eciPos: SIMD3<Double>, at date: Date) -> (lat: Double, lon: Double, altKm: Double) {
        let ecef = eciToEcef(eciPos: eciPos, at: date)
        let res = CoordinateUtils.ecefToGeodetic(ecef)
        return (res.lat, res.lon, res.altM / 1000.0)
    }
}
