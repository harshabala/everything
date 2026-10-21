#!/bin/sh
# Build and run the test suite. Works with full Xcode or with Command Line Tools only.
# With CLT, XCTest is unavailable, so the tests use Swift Testing; this script points
# swift at the testing macro plugin and (if present) the macOS 26 SDK, whose
# SwiftUI macros plugin the newer CLT SDK lacks.
set -eu
cd "$(dirname "$0")/.."
CLT=/Library/Developer/CommandLineTools
set --
if ! xcode-select -p 2>/dev/null | grep -q Xcode.app; then
  [ -d "$CLT/SDKs/MacOSX26.sdk" ] && set -- --sdk "$CLT/SDKs/MacOSX26.sdk"
  set -- "$@" -Xswiftc -plugin-path -Xswiftc "$CLT/usr/lib/swift/host/plugins/testing"
fi
exec swift test "$@"
