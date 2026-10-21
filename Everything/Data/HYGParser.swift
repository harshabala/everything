import Foundation
import simd

struct HYGStar {
    let id: Int
    let hip: Int?
    let hd: Int?
    let hr: Int?
    let gl: String?
    let bf: String?
    let properName: String?
    let ra: Double
    let dec: Double
    let distance: Double
    let pmra: Double
    let pmdec: Double
    let rv: Double?
    let mag: Double
    let absMag: Double
    let spectrum: String?
    let colorIndex: Double?
    let x: Double
    let y: Double
    let z: Double
    let vx: Double
    let vy: Double
    let vz: Double
    
    var temperature: Double {
        if let bv = colorIndex {
            return 4600.0 * (1.0 / (0.92 * bv + 1.7) + 1.0 / (0.92 * bv + 0.62))
        }
        guard let sp = spectrum?.first else { return 5778 }
        switch sp {
        case "O": return 40000
        case "B": return 20000
        case "A": return 9000
        case "F": return 7000
        case "G": return 5500
        case "K": return 4000
        case "M": return 3000
        default: return 5778
        }
    }
    
    var luminosityClass: String? {
        if let spec = spectrum {
            if spec.contains("IV") { return "IV" }
            if spec.contains("V") { return "V" }
            if spec.contains("III") { return "III" }
            if spec.contains("II") { return "II" }
            if spec.contains("I") { return "I" }
        }
        return nil
    }
    
    var spectralType: String? {
        return spectrum.map { String($0.prefix(1)) }
    }
    
    var color: SIMD4<Float> {
        return AstronomyUtils.syntheticColor(temperature: temperature)
    }
    
    var position: SIMD3<Double> {
        return SIMD3<Double>(x, y, z)
    }
    
    var displayName: String {
        return properName ?? (hip != nil ? "HIP \(hip!)" : (hd != nil ? "HD \(hd!)" : "Star \(id)"))
    }
    
    var name: String? { return properName }
}

class HYGParser {
    var nameIndex: [String: HYGStar] = [:]
    
    func parse(csvURL: URL, progress: ((Int, Int) -> Void)? = nil) throws -> [HYGStar] {
        let content = try String(contentsOf: csvURL, encoding: .utf8)
        var lines = content.components(separatedBy: .newlines)
        guard lines.count > 1 else { return [] }
        
        lines.removeFirst() // header
        var stars: [HYGStar] = []
        let total = lines.count
        
        for (index, line) in lines.enumerated() {
            if line.isEmpty { continue }
            let cols = Self.fields(of: line)
            if cols.count < 37 { continue } // Ensure full parsed row
            
            guard let id = Int(cols[0]),
                  let ra = Double(cols[7]),
                  let dec = Double(cols[8]),
                  let distance = Double(cols[9]),
                  let pmra = Double(cols[10]),
                  let pmdec = Double(cols[11]),
                  let mag = Double(cols[13]),
                  let absMag = Double(cols[14]),
                  let x = Double(cols[17]),
                  let y = Double(cols[18]),
                  let z = Double(cols[19]),
                  let vx = Double(cols[20]),
                  let vy = Double(cols[21]),
                  let vz = Double(cols[22]) else {
                continue
            }
            
            if distance <= 0 || distance >= 200000 { continue }
            
            let properName = cols[6].isEmpty ? nil : cols[6]
            let colorIndex = cols[16].isEmpty ? nil : Double(cols[16])
            
            let star = HYGStar(
                id: id,
                hip: Int(cols[1]),
                hd: Int(cols[2]),
                hr: Int(cols[3]),
                gl: cols[4].isEmpty ? nil : cols[4],
                bf: cols[5].isEmpty ? nil : cols[5],
                properName: properName,
                ra: ra,
                dec: dec,
                distance: distance,
                pmra: pmra,
                pmdec: pmdec,
                rv: Double(cols[12]),
                mag: mag,
                absMag: absMag,
                spectrum: cols[15].isEmpty ? nil : cols[15],
                colorIndex: colorIndex,
                x: x, y: y, z: z,
                vx: vx, vy: vy, vz: vz
            )
            
            stars.append(star)
            
            if let name = properName {
                nameIndex[name.lowercased()] = star
            }
            
            if index % 10000 == 0 {
                progress?(index, total)
            }
        }
        
        stars.sort { $0.mag < $1.mag }
        progress?(total, total)
        return stars
    }
    
    /// Splits one CSV line, honouring double quotes ("a,b" and "" escapes). HYG v4 quotes text fields.
    static func fields(of line: String) -> [String] {
        var fields: [String] = []
        var current = ""
        var inQuotes = false
        var chars = line.makeIterator()
        var pending: Character? = nil
        while let c = pending ?? chars.next() {
            pending = nil
            if inQuotes {
                if c == "\"" {
                    if let next = chars.next() {
                        if next == "\"" { current.append("\"") } else { inQuotes = false; pending = next }
                    } else {
                        inQuotes = false
                    }
                } else {
                    current.append(c)
                }
            } else if c == "\"" {
                inQuotes = true
            } else if c == "," {
                fields.append(current)
                current = ""
            } else {
                current.append(c)
            }
        }
        fields.append(current)
        return fields
    }

    func parseAsync(csvURL: URL, progress: @escaping (Int, Int) -> Void = { _, _ in }) async throws -> [HYGStar] {
        return try await Task.detached(priority: .userInitiated) {
            return try self.parse(csvURL: csvURL, progress: progress)
        }.value
    }
}
