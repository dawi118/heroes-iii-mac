#!/bin/bash
set -euo pipefail
source_dir="$(cd "$(dirname "$0")" && pwd)"
version="$(cat "$source_dir/VERSION")"
output="${1:-/private/tmp/homm35-mac-launcher/Heroes III for Mac.app}"
mkdir -p "$output/Contents/MacOS" "$output/Contents/Resources"
build_dir="$(mktemp -d /private/tmp/heroes-mac-build.XXXXXX)"
trap 'rm -rf "$build_dir"' EXIT
module_cache="${TMPDIR:-/private/tmp}/heroes-mac-swift-module-cache"
mkdir -p "$module_cache"
compiler="${HEROES_SWIFTC:-$(xcrun --find swiftc)}"
sdk="${HEROES_MACOS_SDK:-$(xcrun --show-sdk-path)}"
# Some recent command-line-tools distributions omit Intel compatibility archives.
# Use the existing full Xcode toolchain when it supplies them; install nothing.
compatibility_lib="$(dirname "$compiler")/../lib/swift/macosx/libswiftCompatibility56.a"
if ! xcrun lipo "$compatibility_lib" -verify_arch x86_64 >/dev/null 2>&1; then
    xcode_compiler="/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
    if [[ -z "${HEROES_SWIFTC:-}" && -x "$xcode_compiler" ]]; then compiler="$xcode_compiler"; fi
fi
# Select an installed SDK that actually supports both architectures and macOS 11.
# Do not silently drop the Intel slice or raise the promised deployment target.
sdk="$(python3 - "$sdk" <<'PY'
import json, os, sys
from pathlib import Path
requested = Path(sys.argv[1])
candidates = [requested] if os.environ.get('HEROES_MACOS_SDK') else [requested, *requested.parent.glob('MacOSX*.sdk'), *Path('/Library/Developer/CommandLineTools/SDKs').glob('MacOSX*.sdk')]
valid = []
for path in candidates:
    try:
        info = json.loads((path/'SDKSettings.json').read_text())
        target = info['SupportedTargets']['macosx']
        if '11.0' in target.get('ValidDeploymentTargets', []) and {'arm64', 'x86_64'} <= set(target['Archs']):
            valid.append((tuple(map(int, info['Version'].split('.'))), path))
    except (OSError, KeyError, ValueError):
        continue
if not valid:
    sys.exit('No installed SDK supports macOS 11 and both architectures. Set HEROES_MACOS_SDK to a compatible SDK.')
print(max(valid, key=lambda item: item[0])[1])
PY
)"
printf 'Compiler: %s\nSDK: %s\n' "$compiler" "$sdk"
# Swift's top-level entry point must be main.swift when compiling several files.
cp -X "$source_dir/HeroesMac.swift" "$build_dir/main.swift"
for file in PortingKit.swift Preparation.swift ModImport.swift ScriptImport.swift Theme.swift Tests.swift; do cp -X "$source_dir/$file" "$build_dir/$file"; done
for arch in arm64 x86_64; do
    "$compiler" -sdk "$sdk" -module-cache-path "$module_cache" -target "$arch-apple-macos11.0" "${HEROES_SWIFT_OPTIMIZATION:--O}" -framework AppKit \
        "$build_dir/main.swift" "$build_dir/PortingKit.swift" "$build_dir/Preparation.swift" "$build_dir/ModImport.swift" "$build_dir/ScriptImport.swift" "$build_dir/Theme.swift" "$build_dir/Tests.swift" -o "$build_dir/HeroesMac-$arch"
done
xcrun lipo -create "$build_dir/HeroesMac-arm64" "$build_dir/HeroesMac-x86_64" -output "$output/Contents/MacOS/HeroesMac"
for artwork in HeroesArtwork.png WoGArtwork.png; do cp -X "$source_dir/$artwork" "$output/Contents/Resources/$artwork"; done
for doc in START_HERE.html README.html INSTALL.html MODDING.html TESTING.html ARTWORK.html; do cp -X "$source_dir/$doc" "$output/Contents/Resources/$doc"; done
cat > "$output/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>HeroesMac</string>
<key>CFBundleIdentifier</key><string>local.heroesiii.portingkit-launcher</string>
<key>CFBundleName</key><string>Heroes III for Mac</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>2</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>LSMinimumSystemVersion</key><string>11.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
# Only generated build output: iCloud may add Finder metadata that codesign rejects.
xattr -cr "$output"
codesign --force --sign - "$output"
codesign --verify --deep --strict "$output"
"$output/Contents/MacOS/HeroesMac" --self-test
printf 'Built %s\n' "$output"
