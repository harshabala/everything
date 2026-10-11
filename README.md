# Everything

A native macOS universe simulator written in Swift and Metal. It renders stars, planets, the Sun, satellites and deep-sky objects on the GPU and combines that with celestial-mechanics code (Keplerian orbits, SGP4 satellite propagation, an N-body simulator) so you can scrub through time. The design intent is described in [`docs/superpowers/specs/2026-04-10-cosmos-universe-simulator-design.md`](docs/superpowers/specs/2026-04-10-cosmos-universe-simulator-design.md); that document is a design spec, so parts of it may be ahead of the code.

## What is in the code

- **Metal renderers** (`Everything/Renderer`): skybox, stars, planetary bodies and rings, atmosphere, Sun, orbits, constellations, deep-sky objects, galaxies, nebulae, comets, black holes, satellites, labels, overlays, and a post-process pass (bloom and related effects are toggled from settings). Shader source is embedded in `Renderer/Renderer.swift`; `Shaders/Shaders.metal` is excluded from the SwiftPM target.
- **Simulation** (`Everything/Simulation`): ephemeris, Keplerian orbits, SGP4, N-body simulator, time controller.
- **Spatial engine** (`Everything/Engine`): camera, nested reference frames, scene graph, picking, input handling.
- **Data** (`Everything/Data`): parsers for the HYG star catalog, NGC objects and TLE data; dataset registry/downloader, live-data manager, search index, storage manager.
- **UI** (`Everything/UI`): SwiftUI overlays on the Metal view, including HUD, search bar, timeline bar, object inspector, settings, onboarding, and creators for hypothetical comets and black holes.

Datasets are not bundled; they are downloaded at runtime (the datasets folder is git-ignored).

## Requirements

- macOS 14 or later (`Package.swift`: `.macOS(.v14)`)
- Swift 6.0 toolchain (swift-tools-version 6.0; the target builds in Swift 5 language mode)
- A Metal-capable GPU
- Frameworks linked: Metal, MetalKit, ModelIO, Network, Security

## Build, run and test

```bash
swift build -c release
swift run Everything
swift test        # Tests/EverythingTests (parsers, orbits, SGP4, N-body, spatial engine, Metal integration)
```

## Structure

```
Everything/
  App/ Data/ Engine/ Renderer/ Shaders/ Simulation/ UI/ Utils/ Resources/
Tests/EverythingTests/
docs/superpowers/specs/   Design spec
Package.swift
```

## License

No license file is included in this repository; all rights reserved by the owner unless one is added.
