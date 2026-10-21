import Testing
import Foundation
import simd
@testable import Everything

struct HYGParserTests {
    
    @Test func testInstantiation() {
        let parser = HYGParser()
        #expect(parser != nil)
    }
    
    @Test func testParseInvalidURL() {
        let parser = HYGParser()
        #expect(throws: (any Error).self) { try parser.parse(csvURL: URL(fileURLWithPath: "/nonexistent/file.csv")) }
    }
    
    @Test func testHYGStarProperties() {
        let star = HYGStar(
            id: 1,
            hip: 1234,
            hd: 5678,
            hr: 9012,
            gl: "Gl 123",
            bf: "BF 1",
            properName: "TestStar",
            ra: 10.0,
            dec: 20.0,
            distance: 10.0,
            pmra: 1.0,
            pmdec: 0.5,
            rv: 10.0,
            mag: 5.0,
            absMag: 2.5,
            spectrum: "G2V",
            colorIndex: 0.65,
            x: 1.0, y: 2.0, z: 3.0,
            vx: 0.0, vy: 0.0, vz: 0.0
        )
        
        #expect(star.properName == "TestStar")
        #expect(star.displayName == "TestStar")
        #expect(star.position != SIMD3<Double>.zero)
        #expect(star.temperature > 0)
    }
    
    @Test func testSpectralTemperature() {
        let starO = HYGStar(
            id: 1, hip: nil, hd: nil, hr: nil, gl: nil, bf: nil, properName: nil,
            ra: 0, dec: 0, distance: 100, pmra: 0, pmdec: 0, rv: nil,
            mag: 5, absMag: 0, spectrum: "O5V", colorIndex: nil,
            x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0
        )
        
        #expect(starO.temperature > 30000)
    }
}
/// Rows copied verbatim from HYG v4.1 (`hygdata_v41.csv`), which quotes text fields.
struct HYGv41FormatTests {
    static let csv = #"""
    "id","hip","hd","hr","gl","bf","proper","ra","dec","dist","pmra","pmdec","rv","mag","absmag","spect","ci","x","y","z","vx","vy","vz","rarad","decrad","pmrarad","pmdecrad","bayer","flam","con","comp","comp_primary","base","lum","var","var_min","var_max"
    0,,,,"","",Sol,0.0,0.0,0.0,0.0,0.0,0.0,-26.7,4.85,G2V,0.656,0.000005,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,"","","",1,0,"",1.0,"",,
    1,1,224700,,"","","",0.00006,1.089009,219.7802,-5.2,-1.88,0.0,9.1,2.39,F5,0.482,219.740502,0.003449,4.177065,0.00000004,-0.00000554,-0.000002,0.0000156934097753,0.01900678824815125,-0.0000000252103114,-0.000000009114497,"","",Psc,1,1,"",9.638290236239703,"",,
    32263,32349,48915,2491,Gl 244A,"9Alp CMa",Sirius,6.752481,-16.716116,2.6371,-546.01,-1223.08,-9.4,-1.44,1.454,A0m...,0.009,-0.494323,2.476731,-0.758485,0.00000953,-0.00001207,-0.00001221,1.7677953696021995,-0.291751258517685,-0.0000026471311772,-0.000005929659164,Alp,"9",CMa,1,32263,Gl 244,22.824433121735034,"",-1.333,-1.523
    """#

    private func parse() throws -> [HYGStar] {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("hyg-\(UUID().uuidString).csv")
        try Data(Self.csv.utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        return try HYGParser().parse(csvURL: url)
    }

    @Test func stripsQuotesFromTextFields() throws {
        let stars = try parse()
        #expect(stars.map(\.id) == [32263, 1]) // sorted by magnitude; Sol (distance 0) is skipped
        let sirius = stars[0]
        #expect(sirius.properName == "Sirius")
        #expect(sirius.bf == "9Alp CMa")
        #expect(sirius.gl == "Gl 244A")
        #expect(sirius.mag == -1.44)
        #expect(sirius.spectrum == "A0m...")
        let anonymous = stars[1]
        #expect(anonymous.properName == nil)
        #expect(anonymous.bf == nil)
        #expect(anonymous.displayName == "HIP 1")
    }

    @Test func csvFieldSplitterHandlesQuotes() {
        #expect(HYGParser.fields(of: #"1,"a,b","",x,"say ""hi"""#) == ["1", "a,b", "", "x", #"say "hi""#])
    }

    @Test func subgiantIsNotReportedAsDwarf() {
        let star = HYGStar(id: 1, hip: nil, hd: nil, hr: nil, gl: nil, bf: nil, properName: nil,
                           ra: 0, dec: 0, distance: 1, pmra: 0, pmdec: 0, rv: nil, mag: 1, absMag: 1,
                           spectrum: "B2IV", colorIndex: nil, x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0)
        #expect(star.luminosityClass == "IV")
    }
}
