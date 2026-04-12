import XCTest
import simd
@testable import Everything

final class SGP4Tests: XCTestCase {
    
    func testInstantiation() {
        let propagator = SGP4Propagator()
        XCTAssertNotNil(propagator)
    }
    
    func testInitializeWithTLE() {
        let propagator = SGP4Propagator()
        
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
        
        let state = propagator.initialize(tle: tle)
        XCTAssertEqual(state.tle.noradID, 25544)
    }
    
    func testPropagate() {
        let propagator = SGP4Propagator()
        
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
        
        let state = propagator.initialize(tle: tle)
        guard let result = propagator.propagate(state: state, tle: tle, minutesSinceEpoch: 60.0) else {
            XCTFail("Propagate returned nil")
            return
        }
        
        XCTAssertNotEqual(result.position, SIMD3<Double>.zero)
        XCTAssertNotEqual(result.velocity, SIMD3<Double>.zero)
    }
    
    func testJulianDate() {
        let propagator = SGP4Propagator()
        let jd = propagator.julianDate(from: Date(timeIntervalSince1970: 0))
        XCTAssertGreaterThan(jd, 0)
    }
}