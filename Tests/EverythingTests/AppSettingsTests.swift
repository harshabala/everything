import Testing
import Foundation
@testable import Everything

@MainActor
struct AppSettingsTests {
    @Test func encodingRoundTripsChangedValues() throws {
        let settings = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        settings.bloomIntensity = 0.25
        settings.qualityPreset = .ultra
        settings.starLabelMode = .all
        settings.trailLength = 512

        let data = try JSONEncoder().encode(settings)
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["trailLength"] as? Int == 512)

        let restored = try JSONDecoder().decode(AppSettings.self, from: data)
        #expect(restored.bloomIntensity == 0.25)
        #expect(restored.qualityPreset == .ultra)
        #expect(restored.starLabelMode == .all)
        #expect(restored.trailLength == 512)
    }

    @Test func missingKeysFallBackToDefaults() throws {
        let settings = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        #expect(settings.trailLength == 200)
        #expect(settings.showTrails == true)
    }
}
