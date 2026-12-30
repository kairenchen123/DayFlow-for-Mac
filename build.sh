#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

case "${1:-build}" in
    build|test) ;;
    *) echo "Usage: ./build.sh [build|test]" >&2; exit 2 ;;
esac

out="$PWD/build"
mkdir -p "$out"
sdk="${SDKROOT:-$(xcrun --sdk macosx --show-sdk-path)}"
# Some CLT 27 installations lack the SwiftUI macro plugin. Respect explicit SDKROOT.
fallback=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk
if [[ -z "${SDKROOT:-}" && "$sdk" == /Library/Developer/CommandLineTools/* && -d "$fallback" ]]; then
    sdk="$fallback"
fi
flags=(-sdk "$sdk" -target "$(uname -m)-apple-macos14.0" -swift-version 5
       -module-cache-path "${DAYFLOW_CACHE:-$out/Modules}")

if [[ ${1:-} == test ]]; then
    xcrun swiftc "${flags[@]}" Sources/App/MenuPlacement.swift Sources/Calendar/*.swift \
        Sources/Data/*.swift Tests/Checks.swift -o "$out/checks"
    exec "$out/checks"
fi

app="$out/日序.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$out/DayFlow.iconset"
cp Resources/Info.plist "$app/Contents/"
xcrun swiftc "${flags[@]}" Tools/Icon.swift -o "$out/icon-tool"
"$out/icon-tool" "$out/DayFlow.iconset" "$app/Contents/Resources/DayFlow.icns"
xcrun swiftc "${flags[@]}" -Osize -whole-module-optimization Sources/*/*.swift \
    -o "$app/Contents/MacOS/DayFlow"

# Ad hoc by default. A persistent identity can be selected locally via the environment.
codesign --force --sign "${DAYFLOW_SIGN_IDENTITY:--}" --timestamp=none "$app"
codesign --verify --strict "$app"
echo "Built $app"
