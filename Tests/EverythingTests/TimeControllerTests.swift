import XCTest
import simd
@testable import Everything

@MainActor
final class TimeControllerTests: XCTestCase {
    
    func testToJulianDate() {
        let jd = TimeController.toJulianDate(Date(timeIntervalSince1970: 0))
        XCTAssertGreaterThan(jd, 0)
    }
    
    func testJulianDateEpoch() {
        let jan1970 = Date(timeIntervalSince1970: 0)
        let jd = TimeController.toJulianDate(jan1970)
        XCTAssertEqual(jd, 2440587.5, accuracy: 0.1)
    }
    
    func testJulianDateConsistency() {
        let date1 = Date(timeIntervalSince1970: 86400)
        let date2 = Date(timeIntervalSince1970: 0)
        let jd1 = TimeController.toJulianDate(date1)
        let jd2 = TimeController.toJulianDate(date2)
        let diff = jd1 - jd2
        XCTAssertEqual(diff, 1.0, accuracy: 0.0001)
    }
}