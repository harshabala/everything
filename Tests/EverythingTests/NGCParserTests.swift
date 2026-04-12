import XCTest
import simd
@testable import Everything

final class NGCParserTests: XCTestCase {
    
    func testInstantiation() {
        let parser = NGCParser()
        XCTAssertNotNil(parser)
    }
    
    func testParseInvalidURL() {
        let parser = NGCParser()
        XCTAssertThrowsError(try parser.parse(csvURL: URL(fileURLWithPath: "/nonexistent/ngc.csv")))
    }
    
    func testNGCObjectPosition() {
        let obj = NGCObject(
            id: "M31",
            type: .galaxy,
            ra: 10.68,
            dec: 41.27,
            magnitude: 3.4,
            size: 190.0,
            constellation: "And",
            commonName: "Andromeda"
        )
        
        XCTAssertNotEqual(obj.position, SIMD3<Double>.zero)
    }
    
    func testDeepSkyTypes() {
        XCTAssertEqual(NGCObject.DeepSkyType.galaxy.rawValue, "G")
        XCTAssertEqual(NGCObject.DeepSkyType.nebula.rawValue, "Nb")
        XCTAssertEqual(NGCObject.DeepSkyType.cluster.rawValue, "C")
    }
}