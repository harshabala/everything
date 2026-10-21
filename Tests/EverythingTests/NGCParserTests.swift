import Testing
import Foundation
import simd
@testable import Everything

struct NGCParserTests {
    
    @Test func testInstantiation() {
        let parser = NGCParser()
        #expect(parser != nil)
    }
    
    @Test func testParseInvalidURL() {
        let parser = NGCParser()
        #expect(throws: (any Error).self) { try parser.parse(csvURL: URL(fileURLWithPath: "/nonexistent/ngc.csv")) }
    }
    
    @Test func testNGCObjectPosition() {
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
        
        #expect(obj.position != SIMD3<Double>.zero)
    }
    
    @Test func testDeepSkyTypes() {
        #expect(NGCObject.DeepSkyType.galaxy.rawValue == "G")
        #expect(NGCObject.DeepSkyType.nebula.rawValue == "Nb")
        #expect(NGCObject.DeepSkyType.cluster.rawValue == "C")
    }
}