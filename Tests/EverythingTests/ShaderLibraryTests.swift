import Testing
import Foundation
import Metal
@testable import Everything

/// The shader source is compiled at runtime, so a typo only shows up as a crash at launch.
/// These tests compile it the same way the app does.
struct ShaderLibraryTests {
    nonisolated(unsafe) static let device = MTLCreateSystemDefaultDevice()

    /// Every function the renderers require (makeFunction(name:), vertexName:, fragmentName:).
    /// star_medium_* is optional: StarRenderer skips that pass when it is missing.
    static let requiredFunctions = ["accretion_disk_fragment", "accretion_disk_vertex", "anamorphicBlur_fragment", "atmosphere_fragment", "atmosphere_vertex", "blackhole_fragment", "blackhole_lensing_fragment", "blackhole_lensing_vertex", "blackhole_vertex", "bloomComposite_fragment", "brightnessExtract_fragment", "celestial_fragment", "celestial_vertex", "comet_fragment", "comet_particle_fragment", "comet_particle_vertex", "comet_update_particles", "comet_vertex", "constellation_line_fragment", "constellation_line_vertex", "deep_sky_fragment", "deep_sky_vertex", "galaxy_billboard_fragment", "galaxy_billboard_vertex", "galaxy_fragment", "galaxy_vertex", "gaussianBlur_fragment", "label_fragment", "label_vertex", "nebula_fragment", "nebula_vertex", "orbit_line_fragment", "orbit_line_vertex", "overlay_fragment", "overlay_vertex", "planet_fragment", "planet_vertex", "postprocess_quad_vertex", "ring_fragment", "ring_vertex", "satellite_fragment", "satellite_instanced_fragment", "satellite_instanced_vertex", "satellite_vertex", "skybox_fragment", "skybox_vertex", "star_fragment", "star_fragment_new", "star_vertex", "star_vertex_new", "sun_corona_fragment", "sun_corona_vertex", "sun_fragment", "sun_prominence_fragment", "sun_prominence_vertex", "sun_subsurface_fragment", "sun_subsurface_vertex", "sun_surface_fragment", "sun_surface_vertex", "sun_vertex", "tonemap_fragment"]

    @Test(.enabled(if: device != nil))
    func combinedSourceCompiles() throws {
        _ = try Self.device!.makeLibrary(source: ShaderLibrary.combinedSource, options: nil)
    }

    @Test(.enabled(if: device != nil))
    func everyRequiredFunctionExists() throws {
        let library = try Self.device!.makeLibrary(source: ShaderLibrary.combinedSource, options: nil)
        let missing = Self.requiredFunctions.filter { library.makeFunction(name: $0) == nil }
        #expect(missing.isEmpty, "missing: \(missing)")
    }
}
