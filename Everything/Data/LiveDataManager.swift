import Foundation
import simd

// MARK: - Space Weather Types

enum AlertLevel: Sendable {
    case quiet, active, moderate, strong, severe, extreme
    
    var label: String {
        switch self {
        case .quiet: return "Quiet"
        case .active: return "Active"
        case .moderate: return "Moderate"
        case .strong: return "Strong"
        case .severe: return "Severe"
        case .extreme: return "Extreme"
        }
    }
}

struct SDOImageSet: Sendable {
    let images: [String: Data]
    let fetchedAt: Date
}

struct SolarFlare: Sendable {
    let flrID: String
    let beginTime: Date?
    let peakTime: Date?
    let endTime: Date?
    let classType: String
    let sourceLocation: String
}

struct CMEEvent: Sendable {
    let activityID: String
    let startTime: Date?
    let sourceLocation: String
    let estimatedSpeed: Double?
}

struct GeomagneticStorm: Sendable {
    let gstID: String
    let startTime: Date
    let kpIndex: Double
}

struct SpaceWeatherReport: Sendable {
    let flares: [SolarFlare]
    let cmes: [CMEEvent]
    let storms: [GeomagneticStorm]
    let fetchedAt: Date
    
    var alertLevel: AlertLevel {
        let maxKp = storms.map { $0.kpIndex }.max() ?? 0.0
        let flareClasses = flares.map { $0.classType }
        let hasX = flareClasses.contains { $0.hasPrefix("X") }
        let hasX5 = flareClasses.contains { $0.hasPrefix("X") && (Double($0.dropFirst()) ?? 0) >= 5 }
        let hasM = flareClasses.contains { $0.hasPrefix("M") }
        let hasM5 = flareClasses.contains { $0.hasPrefix("M") && (Double($0.dropFirst()) ?? 0) >= 5 }
        
        if maxKp >= 8.0 { return .extreme }
        if maxKp >= 7.0 || hasX5 { return .severe }
        if maxKp >= 6.0 || hasX { return .strong }
        if maxKp >= 5.0 || hasM5 { return .moderate }
        if maxKp >= 4.0 || hasM { return .active }
        return .quiet
    }
}

struct NearEarthObject: Sendable {
    let id: String
    let name: String
    let absoluteMagnitude: Double
    let estimatedDiameterMinKm: Double
    let estimatedDiameterMaxKm: Double
    let isPotentiallyHazardous: Bool
    let closeApproachDate: Date
    let relativeVelocityKmS: Double
    let missDistanceKm: Double
}

struct APODEntry: Sendable {
    let date: Date
    let title: String
    let explanation: String
    let url: URL
    let hdURL: URL?
    let mediaType: String
    let copyright: String?
}

// MARK: - LiveDataManager

@MainActor
class LiveDataManager: ObservableObject {
    nonisolated(unsafe) private static var _shared_LiveDataManager: LiveDataManager = {
        var instance: LiveDataManager!
        MainActor.assumeIsolated {
            instance = LiveDataManager()
        }
        return instance
    }()
    nonisolated(unsafe) static var shared: LiveDataManager { _shared_LiveDataManager }
    @Published var sdoImagery: SDOImageSet?
    @Published var spaceWeather: SpaceWeatherReport?
    @Published var nearEarthObjects: [NearEarthObject] = []
    @Published var apod: APODEntry?
    @Published var satellites: [TLERecord] = []
    @Published var isRefreshing: Bool = false
    
    var lastSDOUpdate: Date?
    var lastTLEUpdate: Date?
    var lastWeatherUpdate: Date?
    
    private var refreshTask: Task<Void, Never>?
    
    func startAutoRefresh() {
        stopAutoRefresh()
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self = self else { return }
                let now = Date()
                
                if self.lastSDOUpdate == nil || now.timeIntervalSince(self.lastSDOUpdate ?? .distantPast) > 720 {
                    if let img = try? await self.fetchSDOImagery() {
                        self.sdoImagery = img
                        self.lastSDOUpdate = now
                    }
                }
                
                if self.lastWeatherUpdate == nil || now.timeIntervalSince(self.lastWeatherUpdate ?? .distantPast) > 1800 {
                    if let wr = try? await self.fetchSpaceWeather() {
                        self.spaceWeather = wr
                        self.lastWeatherUpdate = now
                    }
                }
                
                if self.lastTLEUpdate == nil || now.timeIntervalSince(self.lastTLEUpdate ?? .distantPast) > 86400 {
                    if let tle = try? await self.fetchTLEs() {
                        self.satellites = tle
                        self.lastTLEUpdate = now
                    }
                }
                
                if self.apod == nil {
                    if let ap = try? await self.fetchAPOD() { self.apod = ap }
                }
                
                if self.nearEarthObjects.isEmpty {
                    if let neos = try? await self.fetchNearEarthObjects() { self.nearEarthObjects = neos }
                }
                
                try? await Task.sleep(nanoseconds: 60 * 1_000_000_000)
            }
        }
    }
    
    func stopAutoRefresh() {
        refreshTask?.cancel()
        refreshTask = nil
    }
    
    // MARK: - SDO Imagery
    
    func fetchSDOImagery() async throws -> SDOImageSet {
        self.isRefreshing = true
        defer { self.isRefreshing = false }
        
        let urls: [String: String] = [
            "0304":  "https://sdo.gsfc.nasa.gov/assets/img/latest/latest_1024_0304.jpg",
            "0171":  "https://sdo.gsfc.nasa.gov/assets/img/latest/latest_1024_0171.jpg",
            "0193":  "https://sdo.gsfc.nasa.gov/assets/img/latest/latest_1024_0193.jpg",
            "0131":  "https://sdo.gsfc.nasa.gov/assets/img/latest/latest_1024_0131.jpg",
            "HMIB":  "https://sdo.gsfc.nasa.gov/assets/img/latest/latest_1024_HMIB.jpg",
            "HMIIC": "https://sdo.gsfc.nasa.gov/assets/img/latest/latest_1024_HMIIC.jpg"
        ]
        
        var results: [String: Data] = [:]
        try await withThrowingTaskGroup(of: (String, Data).self) { group in
            for (key, urlString) in urls {
                group.addTask {
                    guard let url = URL(string: urlString) else { throw URLError(.badURL) }
                    let (data, _) = try await URLSession.shared.data(from: url)
                    return (key, data)
                }
            }
            for try await (key, data) in group {
                results[key] = data
                let cacheFile = self.cacheDirectory().appendingPathComponent("sdo/\(key).jpg")
                try? FileManager.default.createDirectory(at: cacheFile.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? data.write(to: cacheFile)
            }
        }
        return SDOImageSet(images: results, fetchedAt: Date())
    }
    
    // MARK: - Space Weather (DONKI)
    
    func fetchSpaceWeather() async throws -> SpaceWeatherReport {
        let key = APIKeyManager.shared.getKey(for: .nasa)
        let calendar = Calendar.current
        guard let startDate = calendar.date(byAdding: .day, value: -7, to: Date()) else {
            return SpaceWeatherReport(flares: [], cmes: [], storms: [], fetchedAt: Date())
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let startStr = formatter.string(from: startDate)
        
        async let flrData = fetchDONKI(endpoint: "FLR", startDate: startStr, apiKey: key)
        async let cmeData = fetchDONKI(endpoint: "CME", startDate: startStr, apiKey: key)
        async let gstData = fetchDONKI(endpoint: "GST", startDate: startStr, apiKey: key)
        
        let (flrJSON, cmeJSON, gstJSON) = try await (flrData, cmeData, gstData)
        
        let flares = parseFlares(flrJSON)
        let cmes = parseCMEs(cmeJSON)
        let storms = parseStorms(gstJSON)
        
        return SpaceWeatherReport(flares: flares, cmes: cmes, storms: storms, fetchedAt: Date())
    }
    
    private nonisolated func fetchDONKI(endpoint: String, startDate: String, apiKey: String) async throws -> Data {
        let urlStr = "https://api.nasa.gov/DONKI/\(endpoint)?startDate=\(startDate)&api_key=\(apiKey)"
        guard let url = URL(string: urlStr) else { throw URLError(.badURL) }
        let (data, _) = try await URLSession.shared.data(from: url)
        return data
    }
    
    private nonisolated func parseDONKIDate(_ str: String?) -> Date? {
        guard let str = str else { return nil }
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd'T'HH:mmZ"
        fmt.timeZone = TimeZone(identifier: "UTC")
        if let d = fmt.date(from: str) { return d }
        fmt.dateFormat = "yyyy-MM-dd'T'HH:mm:ssZ"
        return fmt.date(from: str)
    }
    
    private nonisolated func parseFlares(_ data: Data) -> [SolarFlare] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        return json.compactMap { dict -> SolarFlare? in
            guard let flrID = dict["flrID"] as? String,
                  let classType = dict["classType"] as? String else { return nil }
            return SolarFlare(
                flrID: flrID,
                beginTime: parseDONKIDate(dict["beginTime"] as? String),
                peakTime: parseDONKIDate(dict["peakTime"] as? String),
                endTime: parseDONKIDate(dict["endTime"] as? String),
                classType: classType,
                sourceLocation: dict["sourceLocation"] as? String ?? ""
            )
        }
    }
    
    private nonisolated func parseCMEs(_ data: Data) -> [CMEEvent] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        return json.compactMap { dict -> CMEEvent? in
            guard let actID = dict["activityID"] as? String else { return nil }
            var speed: Double? = nil
            if let analyses = dict["cmeAnalyses"] as? [[String: Any]],
               let first = analyses.first(where: { $0["isMostAccurate"] as? Bool == true }) {
                speed = first["speed"] as? Double
            }
            return CMEEvent(
                activityID: actID,
                startTime: parseDONKIDate(dict["startTime"] as? String),
                sourceLocation: dict["sourceLocation"] as? String ?? "",
                estimatedSpeed: speed
            )
        }
    }
    
    private nonisolated func parseStorms(_ data: Data) -> [GeomagneticStorm] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        return json.compactMap { dict -> GeomagneticStorm? in
            guard let gstID = dict["gstID"] as? String else { return nil }
            let kp = (dict["allKpIndex"] as? [[String: Any]])?.compactMap { $0["kpIndex"] as? Double }.max() ?? 0
            return GeomagneticStorm(
                gstID: gstID,
                startTime: parseDONKIDate(dict["startTime"] as? String) ?? Date(),
                kpIndex: kp
            )
        }
    }
    
    // MARK: - Near Earth Objects
    
    func fetchNearEarthObjects() async throws -> [NearEarthObject] {
        let key = APIKeyManager.shared.getKey(for: .nasa)
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        let today = fmt.string(from: Date())
        let urlStr = "https://api.nasa.gov/neo/rest/v1/feed?start_date=\(today)&end_date=\(today)&api_key=\(key)"
        guard let url = URL(string: urlStr) else { return [] }
        let (data, _) = try await URLSession.shared.data(from: url)
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let nearObjects = json["near_earth_objects"] as? [String: [[String: Any]]] else { return [] }
        
        return nearObjects.values.flatMap { $0 }.compactMap { dict -> NearEarthObject? in
            guard let id = dict["id"] as? String,
                  let name = dict["name"] as? String else { return nil }
            let absMag = dict["absolute_magnitude_h"] as? Double ?? 0
            let isPotentiallyHazardous = dict["is_potentially_hazardous_asteroid"] as? Bool ?? false
            let diameter = (dict["estimated_diameter"] as? [String: Any])?["kilometers"] as? [String: Any]
            let closeApproach = (dict["close_approach_data"] as? [[String: Any]])?.first
            let velocity = (closeApproach?["relative_velocity"] as? [String: String])?["kilometers_per_second"].flatMap(Double.init) ?? 0
            let missDistance = (closeApproach?["miss_distance"] as? [String: String])?["kilometers"].flatMap(Double.init) ?? 0
            let dateFmt = DateFormatter()
            dateFmt.dateFormat = "yyyy-MMM-dd HH:mm"
            let approachDate = (closeApproach?["close_approach_date_full"] as? String).flatMap { dateFmt.date(from: $0) } ?? Date()
            return NearEarthObject(
                id: id, name: name, absoluteMagnitude: absMag,
                estimatedDiameterMinKm: (diameter?["estimated_diameter_min"] as? Double) ?? 0,
                estimatedDiameterMaxKm: (diameter?["estimated_diameter_max"] as? Double) ?? 0,
                isPotentiallyHazardous: isPotentiallyHazardous,
                closeApproachDate: approachDate,
                relativeVelocityKmS: velocity,
                missDistanceKm: missDistance
            )
        }.sorted { $0.closeApproachDate < $1.closeApproachDate }
    }
    
    // MARK: - APOD
    
    func fetchAPOD() async throws -> APODEntry {
        let key = APIKeyManager.shared.getKey(for: .nasa)
        guard let url = URL(string: "https://api.nasa.gov/planetary/apod?api_key=\(key)") else { throw URLError(.badURL) }
        let (data, _) = try await URLSession.shared.data(from: url)
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let title = json["title"] as? String,
              let explanation = json["explanation"] as? String,
              let urlStr = json["url"] as? String,
              let imageURL = URL(string: urlStr) else { throw URLError(.cannotParseResponse) }
        let hdURL = (json["hdurl"] as? String).flatMap(URL.init(string:))
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        let date = (json["date"] as? String).flatMap { fmt.date(from: $0) } ?? Date()
        return APODEntry(date: date, title: title, explanation: explanation, url: imageURL,
                         hdURL: hdURL, mediaType: json["media_type"] as? String ?? "image",
                         copyright: json["copyright"] as? String)
    }
    
    // MARK: - TLEs
    
    func fetchTLEs() async throws -> [TLERecord] {
        let urls = [
            "https://celestrak.org/NORAD/elements/gp.php?GROUP=stations&FORMAT=tle",
            "https://celestrak.org/NORAD/elements/gp.php?GROUP=active&FORMAT=tle"
        ]
        var all: [TLERecord] = []
        let parser = TLEParser()
        for urlStr in urls {
            guard let url = URL(string: urlStr) else { continue }
            if let (data, _) = try? await URLSession.shared.data(from: url),
               let str = String(data: data, encoding: .utf8),
               let records = try? parser.parse(tleString: str) {
                all.append(contentsOf: records)
            }
        }
        var seen = Set<Int>()
        return all.filter { seen.insert($0.noradID).inserted }
    }
    
    // MARK: - JPL Horizons
    
    func queryHorizons(body: String, at date: Date) async throws -> SIMD3<Double> {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        let dateStr = formatter.string(from: date)
        
        var components = URLComponents(string: "https://ssd.jpl.nasa.gov/api/horizons.api")!
        components.queryItems = [
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "COMMAND", value: "'\(body)'"),
            URLQueryItem(name: "EPHEM_TYPE", value: "VECTORS"),
            URLQueryItem(name: "CENTER", value: "500@10"),
            URLQueryItem(name: "START_TIME", value: dateStr),
            URLQueryItem(name: "STOP_TIME", value: dateStr),
            URLQueryItem(name: "STEP_SIZE", value: "1m")
        ]
        
        guard let url = components.url else { return .zero }
        
        let (data, response) = try await URLSession.shared.data(from: url)
        
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            print("JPL Horizons query failed")
            return .zero
        }
        
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let result = json["result"] as? String else {
            return .zero
        }
        
        let lines = result.components(separatedBy: "\n")
        var x = 0.0, y = 0.0, z = 0.0
        
        for line in lines {
            if line.contains("X =") {
                let parts = line.components(separatedBy: "=")
                if parts.count >= 2 { x = Double(parts[1].trimmingCharacters(in: .whitespaces)) ?? 0 }
            } else if line.contains("Y =") {
                let parts = line.components(separatedBy: "=")
                if parts.count >= 2 { y = Double(parts[1].trimmingCharacters(in: .whitespaces)) ?? 0 }
            } else if line.contains("Z =") {
                let parts = line.components(separatedBy: "=")
                if parts.count >= 2 { z = Double(parts[1].trimmingCharacters(in: .whitespaces)) ?? 0 }
            }
        }
        
        let auToMeters = 1.495978707e11
        return SIMD3<Double>(x * auToMeters, y * auToMeters, z * auToMeters)
    }
    
    // MARK: - Helpers
    
    private func withRetry<T>(maxAttempts: Int, exponential: Double = 2.0, operation: @escaping @Sendable () async throws -> T) async throws -> T {
        var attempts = 0
        while true {
            do {
                return try await operation()
            } catch {
                attempts += 1
                if attempts >= maxAttempts { throw error }
                let sleepTime = pow(exponential, Double(attempts))
                try await Task.sleep(nanoseconds: UInt64(sleepTime * 1_000_000_000))
            }
        }
    }
    
    private func cacheDirectory() -> URL {
        let fm = FileManager.default
        guard let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return URL(fileURLWithPath: "/tmp/Everything/cache")
        }
        let url = appSupport.appendingPathComponent("Everything/cache")
        try? fm.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
