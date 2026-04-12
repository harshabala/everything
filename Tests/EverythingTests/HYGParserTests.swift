import XCTest
import simd
@testable import Everything

final class HYGParserTests: XCTestCase {
    
    func testInstantiation() {
        let parser = HYGParser()
        XCTAssertNotNil(parser)
    }
    
    func testParseInvalidURL() {
        let parser = HYGParser()
        XCTAssertThrowsError(try parser.parse(csvURL: URL(fileURLWithPath: "/nonexistent/file.csv")))
    }
    
    func testHYGStarProperties() {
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
        
        XCTAssertEqual(star.properName, "TestStar")
        XCTAssertEqual(star.displayName, "TestStar")
        XCTAssertNotEqual(star.position, SIMD3<Double>.zero)
        XCTAssertGreaterThan(star.temperature, 0)
    }
    
    func testSpectralTemperature() {
        let starO = HYGStar(
            id: 1, hip: nil, hd: nil, hr: nil, gl: nil, bf: nil, properName: nil,
            ra: 0, dec: 0, distance: 100, pmra: 0, pmdec: 0, rv: nil,
            mag: 5, absMag: 0, spectrum: "O5V", colorIndex: nil,
            x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0
        )
        
        XCTAssertGreaterThan(starO.temperature, 30000)
    }
}