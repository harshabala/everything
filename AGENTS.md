# Everything agent notes

- Swift package (`Package.swift`), single executable target `Everything` plus `EverythingTests`. Build with `swift build`; test with `scripts/test.sh` (wraps `swift test`, works without Xcode). Tests use Swift Testing, not XCTest.
- Default branch is `master`.
- Metal shader source lives as a string in `Everything/Renderer/Renderer.swift`; keep Swift-side vertex layouts and uniform structs in sync with it.
- Datasets are downloaded at runtime and git-ignored; never commit them or API keys.
- The design spec in `docs/superpowers/specs/` is intent, not a status report; check the code before claiming a feature exists.
