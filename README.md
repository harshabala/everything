# Everything

> A native macOS universe simulator in Swift and Metal: stars, planets, deep-sky objects and live satellites you can scrub through time.

![Platform](https://img.shields.io/badge/platform-macOS_14+-lightgrey?logo=apple)
![Swift](https://img.shields.io/badge/Swift-6.0_toolchain-orange?logo=swift)
![License](https://img.shields.io/badge/license-MIT-gray)

<!-- TODO: hero screenshot or demo GIF (e.g. docs/screenshots/hero.png). None is checked in yet. -->

## What it does

- Renders the Sun, planets, nearby stars (HYG catalogue), NGC/IC deep-sky objects (OpenNGC) and satellites (CelesTrak TLEs) on the GPU with Metal.
- Moves them with real celestial mechanics: Keplerian orbits, SGP4 satellite propagation and an N-body simulator, driven by a time controller you can scrub.
- Overlays SwiftUI panels for search, an object inspector, live NASA feeds (APOD, space weather, near-Earth objects) and "what if" creators for hypothetical comets and black holes.

The design intent is in [`docs/superpowers/specs/2026-04-10-cosmos-universe-simulator-design.md`](docs/superpowers/specs/2026-04-10-cosmos-universe-simulator-design.md). It is a design spec, so parts of it are ahead of the code.

## Features

| Area | Where | What is in the code |
|---|---|---|
| Metal renderers | `Everything/Renderer` | Skybox, stars, planetary bodies and rings, atmosphere, Sun, orbits, constellations, deep-sky objects, galaxies, nebulae, comets, black holes, satellites, labels, overlays, and a post-process pass (bloom and related effects toggled from settings). Screenshots. |
| Simulation | `Everything/Simulation` | Ephemeris, Keplerian orbits, SGP4, N-body simulator, time controller. |
| Spatial engine | `Everything/Engine` | Camera, nested reference frames, scene graph, picking, input handling. |
| Data | `Everything/Data` | Parsers for HYG v4.1, OpenNGC and TLE data; dataset registry and downloader (HTTP status and SHA-256 checks); live-data manager; search index; storage manager; NASA API key in the Keychain. |
| UI | `Everything/UI` | HUD, search bar, timeline bar, object inspector, settings, onboarding, dataset manager, APOD card, space-weather indicator, comet and black-hole creators. |

Datasets are not bundled. They download at runtime into `~/Library/Application Support/Everything/datasets/` (and `Everything/Resources/datasets/` is git-ignored in case one is dropped into the source tree).

## Quick start

Requirements:

- macOS 14 or later (`Package.swift`: `.macOS(.v14)`)
- Swift 6.0 toolchain (swift-tools-version 6.0; the target builds in Swift 5 language mode). Full Xcode or Command Line Tools.
- A Metal-capable GPU

```bash
git clone https://github.com/harshabala/everything.git
cd everything
swift build -c release
swift run Everything
```

On first launch the app downloads the essential catalogues (HYG stars and OpenNGC). Satellite TLEs are a standard-priority download.

Optional: get a free NASA API key at [api.nasa.gov](https://api.nasa.gov) and paste it into Settings. It is stored in your Keychain. Without one the app uses NASA's rate-limited `DEMO_KEY`.

### Tests

```bash
scripts/test.sh   # wraps `swift test`; works with Xcode or Command Line Tools only
```

The suite (`Tests/EverythingTests`) uses Swift Testing, not XCTest. It covers the parsers (including real-format HYG and OpenNGC rows), the dataset registry and downloader verification, Keplerian orbits, SGP4, the N-body simulator, the spatial engine, the time controller, settings persistence, and Metal integration (shader library compile, skybox RNG, orbit rendering).

## Architecture

```mermaid
flowchart LR
    subgraph Net["Network (HTTPS)"]
        HYG["HYG v4.1 CSV<br/>(GitHub raw, SHA-256 pinned)"]
        NGC["OpenNGC NGC.csv<br/>(GitHub raw, SHA-256 pinned)"]
        TLE["CelesTrak gp.php TLEs"]
        NASA["NASA APIs<br/>APOD, DONKI, NeoWs, SDO"]
    end

    subgraph App["Everything.app (single process)"]
        UI["SwiftUI overlays<br/>HUD, search, inspector, settings"]
        Coord["AppCoordinator / AppState"]
        Data["Data<br/>registry, downloader, parsers,<br/>live data, search index"]
        Sim["Simulation<br/>Kepler, SGP4, N-body, time"]
        Engine["Spatial engine<br/>camera, frames, picking"]
        Render["Metal renderer<br/>embedded shader source"]
    end

    Disk[("Datasets folder<br/>(Application Support)")]
    KC[("Keychain<br/>NASA API key")]

    HYG & NGC & TLE --> Data
    NASA --> Data
    Data <--> Disk
    UI <--> Coord
    Coord --> Data
    Coord --> Sim
    KC --> Data
    Sim --> Engine
    Data --> Engine
    Engine --> Render
    Render --> UI
```

## Tech stack

| Layer | Technology |
|---|---|
| Language | Swift (6.0 toolchain, Swift 5 language mode) |
| Rendering | Metal, MetalKit, ModelIO (shader source embedded in `Renderer/Renderer.swift`) |
| UI | SwiftUI on an `MTKView` |
| Networking | URLSession, Network framework (connectivity), CryptoKit (SHA-256) |
| Secrets | Security framework (Keychain) |
| Build and tests | Swift Package Manager, Swift Testing |

## Project structure

```
Everything/
  App/ Data/ Engine/ Renderer/ Shaders/ Simulation/ UI/ Utils/ Resources/
Tests/EverythingTests/
docs/plans/               Path-to-10 rating and plan
docs/superpowers/specs/   Design spec
scripts/test.sh           Test runner (Xcode or Command Line Tools)
Package.swift
```

## Status / roadmap

Early, one-person project with no releases yet. See [`docs/plans/2026-10-21-path-to-10.md`](docs/plans/2026-10-21-path-to-10.md) for the full rating and plan.

Done (per the commit history on `master`):

- Test suite ported to Swift Testing, runnable with Command Line Tools via `scripts/test.sh`.
- Essential catalogues point at real, checksum-pinned URLs; the downloader rejects non-2xx responses and verifies SHA-256.
- HYG v4.1 (quoted CSV) and OpenNGC (sexagesimal RA/Dec) parse correctly.
- Embedded Metal shader compiles; pipeline/binding errors from Metal validation fixed; screenshots work.
- Compiler warnings cleared; settings persist; NASA key kept out of UserDefaults.
- Icon-only buttons have accessibility labels.

Not done yet:

- No `.app` bundle, Developer ID signing or notarization: SwiftPM builds a bare executable.
- The JPL DE440s ephemeris is an optional download but unused: the SPK reader is a stub and planet positions come from Keplerian elements.
- Visual QA of the rendered scenes after datasets download.
- `Renderer.swift` is a ~2,250-line file with the shader embedded as a string; singletons use `nonisolated(unsafe)`.
- CI runs the build and tests on a GitHub macOS runner; Metal-dependent tests may behave differently there than on a local Mac.

## Data sources

Catalogues are downloaded at runtime from their publishers and are not redistributed by this repo:

- [HYG Database](https://github.com/astronexus/HYG-Database) by David Nash / astronexus, CC BY-SA 4.0
- [OpenNGC](https://github.com/mattiaverga/OpenNGC) by Mattia Verga, CC BY-SA 4.0
- [CelesTrak](https://celestrak.org) TLE data
- NASA open APIs ([api.nasa.gov](https://api.nasa.gov): APOD, DONKI, NeoWs), NASA SDO imagery, JPL Horizons and DE440s

## Security

See [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE) © 2026 Harsha Balakrishnan. Downloaded datasets keep their own licenses (see Data sources).
