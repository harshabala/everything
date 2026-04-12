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
    }

    var id: String
    var type: DeepSkyType
    var ra: Double
    var dec: Double
    var magnitude: Double?
    var size: Double?
    var constellation: String?
    var commonName: String?
    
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

class NGCParser {
    func parse(csvURL: URL) throws -> [NGCObject] {
        var objects: [NGCObject] = []
        let content = try String(contentsOf: csvURL, encoding: .utf8)
        let lines = content.components(separatedBy: .newlines)
        for (idx, line) in lines.enumerated() {
            if idx == 0 || line.isEmpty { continue }
            let fields = line.components(separatedBy: ";")
            if fields.count < 10 { continue }
            
            let name = fields[0]
            let typeStr = fields[1]
            let type = NGCObject.DeepSkyType(rawValue: typeStr) ?? .other
            
            guard let ra = Double(fields[2]), let dec = Double(fields[3]) else { continue }
            
            let const = fields[4].isEmpty ? nil : fields[4]
            let magnitude = Double(fields[8])
            let size = Double(fields[5])
            
            objects.append(NGCObject(id: name, type: type, ra: ra, dec: dec, magnitude: magnitude, size: size, constellation: const, commonName: nil))
        }
        return objects
    }
}
