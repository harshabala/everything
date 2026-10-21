import Foundation
import simd

// MARK: - Search Types

struct SearchEntry {
    enum EntryType: String { case star, planet, moon, satellite, deepSky, dwarfPlanet, constellation }
    var name: String
    var alternateNames: [String]
    var type: EntryType
    var id: String
    var position: SIMD3<Double>
    var description: String
    var magnitude: Double?
    var distance: Double?
}

struct SearchResult {
    var entry: SearchEntry
    var relevanceScore: Double
    var matchedOn: String
}

// MARK: - Search Index

class SearchIndex {
    var entries: [SearchEntry] = []
    private var nameIndex: [String: [Int]] = [:] // prefix → indices into entries
    
    func build(stars: [HYGStar], bodies: [CelestialBodyInfo], satellites: [TLERecord], deepSky: [NGCObject]) {
        var newEntries: [SearchEntry] = []
        
        // Solar system bodies
        for body in bodies {
            let t: SearchEntry.EntryType
            switch body.type {
            case .planet: t = .planet
            case .dwarfPlanet: t = .dwarfPlanet
            case .star: t = .star
            case .moon: t = .moon
            default: t = .planet
            }
            newEntries.append(SearchEntry(
                name: body.name,
                alternateNames: body.alternateNames,
                type: t,
                id: "body-\(body.id.rawValue)",
                position: .zero,
                description: body.description,
                magnitude: body.apparentMagnitude,
                distance: nil
            ))
        }
        
        // Stars — only index named stars for performance
        for star in stars {
            guard let name = star.properName, !name.isEmpty else { continue }
            newEntries.append(SearchEntry(
                name: name,
                alternateNames: [star.hip.map { "HIP \($0)" }, star.hd.map { "HD \($0)" }].compactMap { $0 },
                type: .star,
                id: "star-\(star.id)",
                position: star.position * 3.086e16,
                description: "Spectral type \(star.spectrum ?? "unknown"), \(String(format: "%.1f", star.distance)) pc",
                magnitude: star.mag,
                distance: star.distance * 3.086e16
            ))
        }
        
        // Satellites — only named ones
        for tle in satellites {
            let trimmed = tle.name.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, trimmed != "Unknown" else { continue }
            newEntries.append(SearchEntry(
                name: trimmed,
                alternateNames: ["NORAD \(tle.noradID)"],
                type: .satellite,
                id: "sat-\(tle.noradID)",
                position: .zero,
                description: "\(tle.orbitType) orbit, ~\(Int(tle.perigeeAltitude))–\(Int(tle.apogeeAltitude)) km",
                magnitude: nil,
                distance: nil
            ))
        }
        
        // Deep sky objects
        for obj in deepSky {
            let name = obj.commonName ?? obj.id
            newEntries.append(SearchEntry(
                name: name,
                alternateNames: (obj.commonName != nil ? [obj.id] : []) + (obj.messier.map { ["M\($0)", "M \($0)"] } ?? []),
                type: .deepSky,
                id: "dso-\(obj.id)",
                position: obj.position,
                description: "\(obj.type.rawValue) in \(obj.constellation ?? "unknown")",
                magnitude: obj.magnitude,
                distance: nil
            ))
        }
        
        entries = newEntries
        buildNameIndex()
    }
    
    private func buildNameIndex() {
        nameIndex.removeAll()
        for (idx, entry) in entries.enumerated() {
            let allNames = [entry.name] + entry.alternateNames
            for name in allNames {
                let key = String(name.lowercased().prefix(3))
                nameIndex[key, default: []].append(idx)
            }
        }
    }
    
    func search(query: String, limit: Int = 20) -> [SearchResult] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else {
            return popularSearches().map { SearchResult(entry: $0, relevanceScore: 1.0, matchedOn: $0.name) }
        }
        
        var results: [SearchResult] = []
        var seen = Set<String>()
        
        // Use prefix index to narrow down candidates
        let prefix3 = String(q.prefix(3))
        var candidateIndices = Set<Int>()
        for (key, indices) in nameIndex {
            if key.hasPrefix(prefix3) || prefix3.hasPrefix(key) || key.contains(prefix3) {
                candidateIndices.formUnion(indices)
            }
        }
        // If prefix match fails, fall back to full scan for fuzzy
        if candidateIndices.isEmpty {
            candidateIndices = Set(0..<entries.count)
        }
        
        for idx in candidateIndices {
            let entry = entries[idx]
            let allNames = [entry.name] + entry.alternateNames
            var bestScore: Double = 0
            var matchedOn = ""
            
            for name in allNames {
                let lower = name.lowercased()
                var score: Double = 0
                if lower == q { score = 100.0 }
                else if lower.hasPrefix(q) { score = 90.0 }
                else if lower.contains(q) { score = 60.0 }
                else {
                    let dist = levenshtein(q, String(lower.prefix(q.count + 2)))
                    if dist <= 2 { score = 30.0 - Double(dist) * 10.0 }
                }
                
                // Boost named solar system bodies
                if entry.type == .planet || entry.type == .moon || entry.type == .dwarfPlanet {
                    score *= 1.2
                }
                if let mag = entry.magnitude, mag < 3.0 { score += 5.0 }
                
                if score > bestScore { bestScore = score; matchedOn = name }
            }
            
            if bestScore > 5.0 && !seen.contains(entry.id) {
                results.append(SearchResult(entry: entry, relevanceScore: bestScore, matchedOn: matchedOn))
                seen.insert(entry.id)
            }
        }
        
        return results.sorted { $0.relevanceScore > $1.relevanceScore }.prefix(limit).map { $0 }
    }
    
    func popularSearches() -> [SearchEntry] {
        let popularNames = ["Sun", "Moon", "Mars", "Jupiter", "Saturn", "ISS", "Sirius", "Earth", "Venus", "Mercury"]
        return popularNames.compactMap { name in entries.first { $0.name == name } }
    }
    
    private func levenshtein(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var dist = Array(repeating: Array(repeating: 0, count: b.count + 1), count: a.count + 1)
        for i in 0...a.count { dist[i][0] = i }
        for j in 0...b.count { dist[0][j] = j }
        for i in 1...a.count {
            for j in 1...b.count {
                dist[i][j] = a[i-1] == b[j-1] ? dist[i-1][j-1] :
                    min(dist[i-1][j]+1, dist[i][j-1]+1, dist[i-1][j-1]+1)
            }
        }
        return dist[a.count][b.count]
    }
}
