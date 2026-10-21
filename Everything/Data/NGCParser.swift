import Foundation
import simd

struct NGCObject {
    enum DeepSkyType: String {
        case galaxy = "G"
        case nebula = "Nb"
        case cluster = "C"
        case planetaryNebula = "PN"
        case openCluster = "OC"
        case globularCluster = "GC"
        case supernovaRemnant = "SNR"
        case other = "Other"

        /// Maps an OpenNGC `Type` code. Returns nil for entries that are not real objects.
        init?(openNGCCode code: String) {
            switch code {
            case "G", "GPair", "GTrpl", "GGroup": self = .galaxy
            case "OCl", "*Ass": self = .openCluster
            case "GCl": self = .globularCluster
            case "PN": self = .planetaryNebula
            case "Neb", "HII", "EmN", "RfN", "Cl+N": self = .nebula
            case "SNR": self = .supernovaRemnant
            case "Dup", "NonEx": return nil
            default: self = .other
            }
        }
    }

    var id: String
    var type: DeepSkyType
    var ra: Double
    var dec: Double
    var magnitude: Double?
    var size: Double?
    var constellation: String?
    var commonName: String?
    var messier: Int? = nil
    
    var position: SIMD3<Double> {
        let distance = 1000.0 // Default estimation
        let ra_rad = ra * 15 * .pi / 180
        let dec_rad = dec * .pi / 180
        let x = distance * cos(dec_rad) * cos(ra_rad)
        let y = distance * cos(dec_rad) * sin(ra_rad)
        let z = distance * sin(dec_rad)
        return SIMD3<Double>(x, y, z)
    }
}

/// Parses the OpenNGC `NGC.csv` catalogue (semicolon separated, sexagesimal coordinates).
class NGCParser {
    private enum Column {
        static let name = 0, type = 1, ra = 2, dec = 3, constellation = 4, majorAxis = 5
        static let bMag = 8, vMag = 9, messier = 23, commonNames = 28
    }

    func parse(csvURL: URL) throws -> [NGCObject] {
        var objects: [NGCObject] = []
        let content = try String(contentsOf: csvURL, encoding: .utf8)
        let lines = content.components(separatedBy: .newlines)
        for (idx, line) in lines.enumerated() {
            if idx == 0 || line.isEmpty { continue }
            let fields = line.components(separatedBy: ";")
            if fields.count <= Column.commonNames { continue }
            guard let type = NGCObject.DeepSkyType(openNGCCode: fields[Column.type]),
                  let ra = Self.sexagesimal(fields[Column.ra]),
                  let dec = Self.sexagesimal(fields[Column.dec]) else { continue }

            let constellation = fields[Column.constellation].isEmpty ? nil : fields[Column.constellation]
            let magnitude = Double(fields[Column.vMag]) ?? Double(fields[Column.bMag])
            let size = Double(fields[Column.majorAxis])
            let commonName = fields[Column.commonNames].split(separator: ",").first.map(String.init)

            objects.append(NGCObject(id: fields[Column.name], type: type, ra: ra, dec: dec,
                                     magnitude: magnitude, size: size, constellation: constellation,
                                     commonName: commonName, messier: Int(fields[Column.messier])))
        }
        return objects
    }

    /// "HH:MM:SS.ss" or "+DD:MM:SS.s" to decimal hours or degrees.
    static func sexagesimal(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        let negative = trimmed.hasPrefix("-")
        let parts = trimmed.trimmingCharacters(in: CharacterSet(charactersIn: "+-")).split(separator: ":")
        guard parts.count == 3, let a = Double(parts[0]), let b = Double(parts[1]), let c = Double(parts[2]) else { return nil }
        let value = a + b / 60 + c / 3600
        return negative ? -value : value
    }
}
