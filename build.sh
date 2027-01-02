#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

case "${1:-build}" in
    build|test|test-panel|dmg) ;;
    *) echo "Usage: ./build.sh [build|test|test-panel|dmg]" >&2; exit 2 ;;
esac

out="$PWD/build"
mkdir -p "$out"
sdk="${SDKROOT:-$(xcrun --sdk macosx --show-sdk-path)}"
# Some CLT 27 installations lack the SwiftUI macro plugin. Respect explicit SDKROOT.
fallback=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk
if [[ -z "${SDKROOT:-}" && "$sdk" == /Library/Developer/CommandLineTools/* && -d "$fallback" ]]; then
    sdk="$fallback"
fi
common=(-sdk "$sdk" -swift-version 5
       -module-cache-path "${DAYFLOW_CACHE:-$out/Modules}")

flags=("${common[@]}" -target "$(uname -m)-apple-macos14.0")

if [[ ${1:-} == test ]]; then
    xcrun swiftc "${flags[@]}" Sources/App/MenuPlacement.swift Sources/Calendar/*.swift \
        Sources/Data/*.swift Tests/Checks.swift -o "$out/checks"
    exec "$out/checks"
fi

if [[ ${1:-} == test-panel ]]; then
    xcrun swiftc "${flags[@]}" Sources/App/{DesktopPanel,MenuPlacement}.swift Sources/Calendar/*.swift \
        Sources/Data/*.swift Sources/Views/CalendarView.swift Tests/PanelChecks.swift -o "$out/panel-checks"
    exec "$out/panel-checks"
fi

app="$out/日序.app"
if [[ ${1:-} == dmg ]]; then
    # Stage only this build. Never include the local app or its signing identity.
    stage="$(mktemp -d "$out/image.XXXXXXXX")"
    chmod 755 "$stage"
    app="$stage/日序.app"
fi
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$out/DayFlow.iconset"
cp Resources/Info.plist "$app/Contents/"
xcrun swiftc "${flags[@]}" Tools/Icon.swift -o "$out/icon-tool"
"$out/icon-tool" "$out/DayFlow.iconset" "$app/Contents/Resources/DayFlow.icns"
exe="$app/Contents/MacOS/DayFlow"
compile() {
    local arch="$1" output="$2"
    xcrun swiftc "${common[@]}" -target "$arch-apple-macos14.0" \
        -Osize -whole-module-optimization Sources/*/*.swift -o "$output"
}
if [[ ${1:-} == dmg ]]; then
    for arch in arm64 x86_64; do
        compile "$arch" "$out/DayFlow-$arch"
    done
    xcrun lipo -create "$out/DayFlow-arm64" "$out/DayFlow-x86_64" -output "$exe"
    xcrun lipo "$exe" -verify_arch arm64
    xcrun lipo "$exe" -verify_arch x86_64
    codesign --force --sign - --timestamp=none "$app"
    codesign --verify --strict --all-architectures "$app"
    ln -s /Applications "$stage/Applications"
    hdiutil create -ov -format UDZO -fs HFS+ -volname DayFlow \
        -srcfolder "$stage" "$out/DayFlow.dmg"
    hdiutil verify "$out/DayFlow.dmg"
    (cd "$out" && shasum -a 256 DayFlow.dmg > DayFlow.dmg.sha256)
    echo "Built $out/DayFlow.dmg"
    exit 0
fi
compile "$(uname -m)" "$exe"

# Ad hoc by default. A persistent identity can be selected locally via the environment.
codesign --force --sign "${DAYFLOW_SIGN_IDENTITY:--}" --timestamp=none "$app"
codesign --verify --strict "$app"
echo "Built $app"
