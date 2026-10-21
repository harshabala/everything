import Testing
@testable import Everything

struct SkyboxRNGTests {
    @Test func staysInUnitRangeWithoutTrapping() {
        var rng = SeededRNG(state: 42)
        for _ in 0..<100_000 {
            let value = rng.next()
            #expect(value >= 0 && value < 1)
        }
    }
}
