import Testing
import Foundation
import simd
@testable import Everything

@MainActor
struct TimeControllerTests {
    
    @Test func testToJulianDate() {
        let jd = TimeController.toJulianDate(Date(timeIntervalSince1970: 0))
        #expect(jd > 0)
    }
    
    @Test func testJulianDateEpoch() {
        let jan1970 = Date(timeIntervalSince1970: 0)
        let jd = TimeController.toJulianDate(jan1970)
        #expect(abs((jd) - (2440587.5)) <= 0.1)
    }
    
    @Test func testJulianDateConsistency() {
        let date1 = Date(timeIntervalSince1970: 86400)
        let date2 = Date(timeIntervalSince1970: 0)
        let jd1 = TimeController.toJulianDate(date1)
        let jd2 = TimeController.toJulianDate(date2)
        let diff = jd1 - jd2
        #expect(abs((diff) - (1.0)) <= 0.0001)
    }
}