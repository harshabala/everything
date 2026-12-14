# Security policy

## Reporting a vulnerability

Please report security issues privately through GitHub's
[private vulnerability reporting](https://github.com/harshabala/everything/security/advisories/new)
for this repository. Do not open a public issue for a vulnerability.

Include the affected file or feature, steps to reproduce, and the impact you expect.
This is a one-person hobby project, so responses are best-effort.

## Threat model

- **Local, single-user desktop app.** Everything runs as one macOS process for the logged-in user. It has no server, no accounts, no listening sockets and no telemetry.
- **Outbound HTTPS only.** It fetches public data: HYG and OpenNGC catalogues (GitHub raw), CelesTrak TLEs, NASA APIs (APOD, DONKI, NeoWs), NASA SDO imagery and JPL Horizons.
- **Untrusted input is downloaded data.** Catalogue files and API responses are parsed locally. The essential catalogues (HYG, OpenNGC) are pinned to a SHA-256 checksum, and the downloader rejects non-2xx HTTP responses.
- **One secret: the optional NASA API key.** It is stored in the macOS Keychain, never in UserDefaults or the repo. Without it the app uses NASA's public `DEMO_KEY`.
- **Local files** are limited to the app's Application Support folder (datasets, caches) and user-initiated screenshots.

## Known limitations

These are known and not yet fixed:

- The NASA API key travels as an `api_key` URL query parameter, because that is how api.nasa.gov authenticates. It can appear in URL-level logs or proxies between you and NASA.
- Satellite TLEs, the optional DE440s ephemeris and live NASA data have no checksum: they change over time, so only HTTPS protects them.
- The APOD image URL comes from the API response and is loaded without a host allowlist.
- The app is built with SwiftPM as a bare executable: there is no signed, notarized `.app` bundle and no App Sandbox entitlement yet.
- No dedicated security audit section exists for this project yet.

No secrets are committed to this repository. If you find one, please report it as above.
