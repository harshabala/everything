import Foundation

enum OrbitType {
    case leo, meo, geo, heo, deepSpace
}

struct TLERecord {
    let name: String
    let noradID: Int
    let classification: Character
    let internationalDesignator: String
    let epochYear: Int
    let epochDay: Double
    let epoch: Date
    let meanMotionDot: Double
    let meanMotionDDot: Double
    let bstar: Double
    let ephemerisType: Int
    let elementSetNumber: Int
    let checksum1: Int
    let inclination: Double
    let raan: Double
    let eccentricity: Double
    let argPerigee: Double
    let meanAnomaly: Double
    let meanMotion: Double
    let revolutionNumber: Int
    let checksum2: Int
    
    var orbitalPeriod: Double { // in minutes
        return 1440.0 / meanMotion
    }
    
    var semiMajorAxis: Double { // in km
        let mu = 398600.4418
        let n = meanMotion * 2.0 * .pi / 86400.0
        return pow(mu / (n * n), 1.0/3.0)
    }
    
    var apogeeAltitude: Double {
        return semiMajorAxis * (1.0 + eccentricity) - 6378.137
    }
    
    var perigeeAltitude: Double {
        return semiMajorAxis * (1.0 - eccentricity) - 6378.137
    }
    
    var orbitType: OrbitType {
        let perigee = perigeeAltitude
        let apogee = apogeeAltitude
        let periodMinutes = orbitalPeriod
        
        if periodMinutes > 10000 {
            return .deepSpace
        } else if eccentricity > 0.2 {
            return .heo
        } else if abs(periodMinutes - 1436.0) < 50.0 {
            return .geo
        } else if altitude(perigee: perigee, apogee: apogee) > 2000.0 {
            return .meo
        } else {
            return .leo
        }
    }
    
    private func altitude(perigee: Double, apogee: Double) -> Double {
        return (perigee + apogee) / 2.0
    }
}

class TLEParser {
    
    func parseFile(url: URL) throws -> [TLERecord] {
        let contents = try String(contentsOf: url, encoding: .utf8)
        return try parse(tleString: contents)
    }
    
    func parseAsync(url: URL) async throws -> [TLERecord] {
        return try await Task.detached(priority: .userInitiated) {
            return try self.parseFile(url: url)
        }.value
    }
    
    func parse(tleString: String) throws -> [TLERecord] {
        var lines = tleString.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        
        var records: [TLERecord] = []
        var i = 0
        
        while i < lines.count {
            let L1 = lines[i]
            
            // Handle 2-line or 3-line format
            if L1.hasPrefix("1 ") && i + 1 < lines.count && lines[i+1].hasPrefix("2 ") {
                if let record = parseRecord(name: "Unknown", line1: L1, line2: lines[i+1]) {
                    records.append(record)
                }
                i += 2
            } else if i + 2 < lines.count && lines[i+1].hasPrefix("1 ") && lines[i+2].hasPrefix("2 ") {
                if let record = parseRecord(name: L1, line1: lines[i+1], line2: lines[i+2]) {
                    records.append(record)
                }
                i += 3
            } else {
                i += 1 // Skip unrecognized pattern
            }
        }
        return records
    }
    
    private func parseRecord(name: String, line1: String, line2: String) -> TLERecord? {
        guard line1.count >= 68 && line2.count >= 68 else { return nil }
        
        guard validateChecksum(line: line1) && validateChecksum(line: line2) else { return nil }
        
        let sub = { (s: String, idx: Int, len: Int) -> String in
            let start = s.index(s.startIndex, offsetBy: idx)
            let end = s.index(start, offsetBy: len)
            return String(s[start..<end])
        }
        
        let subTrim = { (s: String, idx: Int, len: Int) -> String in
            return sub(s, idx, len).trimmingCharacters(in: .whitespaces)
        }
        
        // Line 1
        guard let noradID = Int(subTrim(line1, 2, 5)),
              let epochYearRaw = Int(subTrim(line1, 18, 2)),
              let epochDay = Double(subTrim(line1, 20, 12)) else { return nil }
        
        let classification = line1[line1.index(line1.startIndex, offsetBy: 7)]
        let intDesignator = subTrim(line1, 9, 8)
        let meanMotionDot = Double(subTrim(line1, 33, 10)) ?? 0.0
        let meanMotionDDot = decodeTLEExponent(subTrim(line1, 44, 8))
        let bstar = decodeTLEExponent(subTrim(line1, 53, 8))
        let ephType = Int(subTrim(line1, 62, 1)) ?? 0
        let elemSet = Int(subTrim(line1, 64, 4)) ?? 0
        let ck1 = Int(subTrim(line1, 68, 1)) ?? 0
        
        // Line 2
        guard let inclination = Double(subTrim(line2, 8, 8)),
              let raan = Double(subTrim(line2, 17, 8)),
              let eccentricity = Double("0." + subTrim(line2, 26, 7).replacingOccurrences(of: " ", with: "0")),
              let argPerigee = Double(subTrim(line2, 34, 8)),
              let meanAnomaly = Double(subTrim(line2, 43, 8)),
              let meanMotion = Double(subTrim(line2, 52, 11)) else { return nil }
              
        let revNum = Int(subTrim(line2, 63, 5)) ?? 0
        let ck2 = Int(subTrim(line2, 68, 1)) ?? 0
        
        // Epoch Date calculation
        let actualYear = (epochYearRaw >= 57) ? (1900 + epochYearRaw) : (2000 + epochYearRaw)
        var components = DateComponents()
        components.year = actualYear
        components.day = 1
        components.hour = 0
        components.minute = 0
        components.second = 0
        
        let calendar = Calendar(identifier: .gregorian)
        guard let startOfYear = calendar.date(from: components) else { return nil }
        let epoch = startOfYear.addingTimeInterval((epochDay - 1.0) * 86400.0)
        
        return TLERecord(
            name: name,
            noradID: noradID,
            classification: classification,
            internationalDesignator: intDesignator,
            epochYear: actualYear,
            epochDay: epochDay,
            epoch: epoch,
            meanMotionDot: meanMotionDot,
            meanMotionDDot: meanMotionDDot,
            bstar: bstar,
            ephemerisType: ephType,
            elementSetNumber: elemSet,
            checksum1: ck1,
            inclination: inclination,
            raan: raan,
            eccentricity: eccentricity,
            argPerigee: argPerigee,
            meanAnomaly: meanAnomaly,
            meanMotion: meanMotion,
            revolutionNumber: revNum,
            checksum2: ck2
        )
    }
    
    private func validateChecksum(line: String) -> Bool {
        guard line.count >= 69 else { return false }
        var sum = 0
        for char in line.dropLast() {
            if let val = Int(String(char)) { sum += val }
            else if char == "-" { sum += 1 }
        }
        guard let lastChar = line.last else { return false }
        guard let expected = Int(String(lastChar)) else { return false }
        return (sum % 10) == expected
    }
    
    func decodeTLEExponent(_ s: String) -> Double {
        let trimmed = s.replacingOccurrences(of: " ", with: "")
        if trimmed.isEmpty { return 0.0 }
        
        let isNegative = trimmed.hasPrefix("-")
        let str = isNegative ? String(trimmed.dropFirst()) : trimmed
        
        if let signRange = str.rangeOfCharacter(from: CharacterSet(charactersIn: "-+")) {
            let mantissaStr = String(str[..<signRange.lowerBound])
            let expStr = String(str[signRange.lowerBound...])
            if let mantissa = Double("0." + mantissaStr), let exponent = Double(expStr) {
                let res = mantissa * pow(10.0, exponent)
                return isNegative ? -res : res
            }
        }
        return 0.0
    }
}
