import XCTest
import simd
@testable import Everything

final class TLEParserTests: XCTestCase {
    
    func testInstantiation() {
        let parser = TLEParser()
        XCTAssertNotNil(parser)
    }
    
    func testParseTLEString() throws {
        let parser = TLEParser()
        
        let tleString = """
        TEST SAT
        1 99999U 99999A   99999.00000000  .00000000  00000-0  10000-4 0  9990
        2 99999  51.6400 119.5300 0006703  85.2820 274.8490 15.49874785214169
        """
        
        let records = try parser.parse(tleString: tleString)
        XCTAssertGreaterThanOrEqual(records.count, 1)
    }
    
    func testOrbitalPeriod() {
        let tle = TLERecord(
            name: "TEST",
            noradID: 25544,
            classification: "U",
            internationalDesignator: "98067A",
            epochYear: 2024,
            epochDay: 1.0,
            epoch: Date(),
            meanMotionDot: 0.00000001,
            meanMotionDDot: 0.0,
            bstar: 0.0,
            ephemerisType: 0,
            elementSetNumber: 1,
            checksum1: 0,
            inclination: 51.6,
            raan: 119.5,
            eccentricity: 0.0006713,
            argPerigee: 85.2,
            meanAnomaly: 247.8,
            meanMotion: 15.49874785,
            revolutionNumber: 1,
            checksum2: 0
        )
        
        XCTAssertGreaterThan(tle.orbitalPeriod, 0)
    }
    
    func testOrbitType() {
        let tle = TLERecord(
            name: "TEST",
            noradID: 25544,
            classification: "U",
            internationalDesignator: "98067A",
            epochYear: 2024,
            epochDay: 1.0,
            epoch: Date(),
            meanMotionDot: 0.00000001,
            meanMotionDDot: 0.0,
            bstar: 0.0,
            ephemerisType: 0,
            elementSetNumber: 1,
            checksum1: 0,
            inclination: 51.6,
            raan: 119.5,
            eccentricity: 0.0006713,
            argPerigee: 85.2,
            meanAnomaly: 247.8,
            meanMotion: 15.49874785,
            revolutionNumber: 1,
            checksum2: 0
        )
        
        XCTAssertNotNil(tle.orbitType)
    }
}