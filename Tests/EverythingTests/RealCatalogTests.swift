import Testing
import Foundation
@testable import Everything

/// Opt-in checks against the full downloaded catalogues:
/// EVERYTHING_HYG_CSV=/path/hygdata_v41.csv EVERYTHING_NGC_CSV=/path/NGC.csv scripts/test.sh
struct RealCatalogTests {
    static let env = ProcessInfo.processInfo.environment

    @Test(.enabled(if: env["EVERYTHING_HYG_CSV"] != nil))
    func fullHYGCatalogParses() throws {
        let start = Date()
        let stars = try HYGParser().parse(csvURL: URL(fileURLWithPath: Self.env["EVERYTHING_HYG_CSV"]!))
        print("HYG: \(stars.count) stars in \(Date().timeIntervalSince(start))s")
        #expect(stars.count > 100_000)
        #expect(stars.contains { $0.properName == "Vega" })
    }

    @Test(.enabled(if: env["EVERYTHING_NGC_CSV"] != nil))
    func fullOpenNGCCatalogParses() throws {
        let objects = try NGCParser().parse(csvURL: URL(fileURLWithPath: Self.env["EVERYTHING_NGC_CSV"]!))
        print("OpenNGC: \(objects.count) objects, \(objects.filter { $0.messier != nil }.count) Messier")
        #expect(objects.count > 13_000)
        #expect(objects.filter { $0.messier != nil }.count > 100)
    }
}
