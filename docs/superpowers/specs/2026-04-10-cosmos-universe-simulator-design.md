# Everything — Hyper-Realistic Universe Simulator

## Context

Build a native macOS desktop application that renders the observable universe at hyper-realistic fidelity. The app uses open-source astronomical datasets, live data feeds, and custom Metal shaders to let users explore everything from Earth's satellites to distant galaxy clusters. Users can inject hypothetical objects (black holes, comets), scrub through time, and manage datasets that adaptively fit within a 25-40GB disk budget.

## Tech Stack

- **Language:** Swift + C++ (compute-heavy kernels)
- **Graphics:** Metal API (macOS-only, maximum GPU utilization)
- **UI:** SwiftUI overlay on MTKView
- **Build:** Xcode / Swift Package Manager
- **Data formats:** FITS, CSV, SPICE/BSP, TLE, USDZ/OBJ, PNG/TIFF/EXR

## Architecture

Five layers, bottom-up:

### 1. Metal Rendering Engine

Multi-pass HDR pipeline with logarithmic depth buffer (handles nanometer to gigaparsec scale in one frame).

**Passes:**

1. **Skybox** — Precomputed HDR cubemap tiles from Gaia DR3. Multiple LODs, streamed as camera orientation changes.
2. **Star billboards** — HYG catalog nearby stars as point sprites. Blackbody color temperature, apparent magnitude brightness, noise-based twinkle.
3. **Planetary bodies** — PBR spheres. Bruneton atmospheric scattering (raymarched). NASA heightmap displacement. Ring systems with shadow casting.
4. **Sun** (Sunshine-grade):
   - Emissive core with limb darkening
   - Granulation: animated multi-scale Voronoi noise simulating convection cells
   - Sunspots: projected from live SDO HMI magnetogram data
   - Corona: volumetric raymarching with radial density falloff + magnetic field lines
   - Prominences/flares: GPU particle systems driven by SDO/AIA 304A imagery
   - Subsurface volumetric emission through photosphere
   - Multi-radius bloom (tight + wide + ultra-wide) + anamorphic streaks
   - Exposure adaptation: camera auto-exposes but never fully compensates — overwhelming, blinding presence. Other objects wash out near the sun.
5. **Satellites** — Instanced rendering from TLE data. Orbit trail lines. Tooltip on hover.
6. **Effects** — Black holes (screen-space gravitational lensing distortion), comet tails (GPU particles with solar wind model), nebulae (volume raymarching from survey data).
7. **Post-process** — ACES tonemapping, bloom, lens flare, chromatic aberration, optional film grain. All toggleable.

### 2. Spatial Engine

Hierarchical coordinate system with nested reference frames:

```
Universe → Supercluster → Galaxy → Star System → Planet → Surface
```

- Each level has its own origin and scale to avoid floating-point precision loss
- Camera seamlessly transitions between reference frames as you zoom
- Logarithmic scroll speed that accelerates at larger scales

### 3. Data Layer

**Storage budget: 25-40GB (user-configurable)**

| Category | Source | Size | Update |
|----------|--------|------|--------|
| Gaia star tiles | ESA Gaia DR3 | 8-12GB | Static |
| Planetary textures | NASA/USGS | 5-8GB | Static |
| Sun live cache | NASA SDO/AIA | 1-2GB | Rolling 30 days |
| Satellite TLEs | CelesTrak | 50MB | Live daily |
| Deep sky survey | DSS/SDSS tiles | 5-8GB | Static |
| Ephemeris | JPL DE440 | 100MB | Static |
| NGC/IC catalog | OpenNGC | 10MB | Static |
| User datasets | Custom | 5-10GB | User-managed |

**Live data integrations:**
- NASA SDO API — solar imagery every 12 min
- CelesTrak — satellite TLE positions
- JPL Horizons API — asteroid/comet ephemeris on demand
- DONKI (NASA) — space weather alerts triggering visual events

**Custom dataset support:** CSV (positions), FITS (images), SPICE (orbits), OBJ/USDZ (3D models)

### 4. Dynamic Storage Manager

Three-tier priority system:

- **Essential (always local, ~500MB):** Ephemeris, HYG stars, NGC catalog, basic planetary textures. App functions offline.
- **Standard (cached, ~10-15GB):** Gaia tiles, hi-res textures, deep sky surveys. Streamed on demand, evicted LRU when disk is tight.
- **Optional (stream when space allows):** Full Gaia dataset, 8K textures, extended surveys.

**Behavior:**
- Monitors free disk via `statvfs`
- Evicts Standard-tier LRU tiles when free disk < configurable threshold (default 10GB)
- Evicted data replaced with lower-LOD or procedural fallbacks — visuals degrade gracefully, never disappear
- Re-fetches higher quality in background when space frees up
- User can pin datasets to prevent eviction, set max disk budget

### 5. Simulation Layer

**Orbital mechanics:**
- Keplerian orbits for known bodies (fast, stable)
- N-body gravity simulation for injected objects (toggle-able)
- JPL ephemeris (DE440) for precise historical/future positions

**Time controls:**
- Play / pause / reverse
- Speed: 1x to 1,000,000x
- Date picker for any point in time
- All known body positions driven by ephemeris at selected time

**Object injection:**
- **Black hole:** Place anywhere, set mass. Gravitational lensing shader + optional accretion disk with Doppler beaming.
- **Comet:** Set orbital parameters or draw trajectory. GPU particle tail oriented by solar wind.
- **Custom:** Import 3D model, assign orbit or fixed position.

### 6. UI Layer (SwiftUI)

Minimal chrome, maximum immersion. HUD disappears when idle.

- **Top bar:** Fuzzy search, location breadcrumb (Universe > Milky Way > Solar System > Earth)
- **Bottom bar:** Timeline scrubber, play/pause, speed, date picker
- **Right panel (toggle):** Object inspector — name, type, distance, magnitude, live stats, Wikipedia link
- **Left panel (toggle):** Dataset manager — storage per dataset, download/enable/disable, disk budget slider, pin control
- **Radial menu (right-click):** Inject black hole / comet / custom object, toggle labels / orbit lines / constellations
- **Settings:** Quality presets, max disk budget, live data toggle, bloom/grain intensity, camera sensitivity

**Keyboard shortcuts:**
- Space: pause/resume | Scroll: zoom | F: focus object | L: labels | O: orbit lines | T: time panel | Cmd+F: search

## Open-Source Data Sources

| Source | URL | What it provides |
|--------|-----|-----------------|
| HYG Database | github.com/astronexus/HYG-Database | 120k star positions, magnitudes, colors |
| ESA Gaia DR3 | gea.esac.esa.int | 1.8B star positions for LOD skybox |
| NASA SPICE/NAIF | naif.jpl.nasa.gov | Planetary ephemeris kernels |
| NASA SDO/AIA | sdo.gsfc.nasa.gov | Live solar imagery (multiple wavelengths) |
| CelesTrak | celestrak.org | Satellite TLE orbital elements |
| OpenNGC | github.com/mattiaverga/OpenNGC | Deep sky object catalog |
| NASA Blue Marble | visibleearth.nasa.gov | Earth textures |
| USGS Astrogeology | astrogeology.usgs.gov | Planetary surface maps |
| DSS | archive.stsci.edu | Digitized Sky Survey tiles |
| SDSS | sdss.org | Sloan Digital Sky Survey |
| JPL Horizons | ssd.jpl.nasa.gov/horizons | On-demand ephemeris API |
| DONKI | api.nasa.gov | Space weather events |
| OpenSpace assets | openspaceproject.com | Pre-built texture packs, globe browsing |

## Verification

1. App builds and launches on macOS, shows Metal-rendered starfield
2. Can zoom from Earth surface → satellites → Moon → Sun → outer solar system → Milky Way → deep sky
3. Sun renders with granulation, corona, bloom matching Sunshine aesthetic
4. Satellites visible in Earth orbit with live TLE positions
5. Can inject a black hole and see gravitational lensing
6. Can inject a comet and see particle tail
7. Time scrubber moves planets to correct historical positions
8. Dataset manager shows storage, can download/evict/pin datasets
9. Disk usage stays within configured budget under storage pressure
10. Live data feeds update solar imagery and satellite positions
