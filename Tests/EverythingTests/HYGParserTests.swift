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