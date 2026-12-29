#!/bin/bash
set -euo pipefail
source_dir="$(cd "$(dirname "$0")" && pwd)"
app="${1:-/private/tmp/heroes-mac-verification/Heroes III for Mac.app}"
bash "$source_dir/build.sh" "$app"
binary="$app/Contents/MacOS/HeroesMac"
xcrun lipo "$binary" -verify_arch arm64
xcrun lipo "$binary" -verify_arch x86_64
codesign --verify --deep --strict "$app"
python3 - "$app" "$source_dir/VERSION" <<'PY'
import plistlib, subprocess, sys
from pathlib import Path
app = Path(sys.argv[1])
version = Path(sys.argv[2]).read_text().strip()
info = plistlib.loads((app/'Contents/Info.plist').read_bytes())
assert info['CFBundleShortVersionString'] == version
assert info['LSMinimumSystemVersion'] == '11.0'
binary = app/'Contents/MacOS/HeroesMac'
for arch in ('arm64', 'x86_64'):
    report = subprocess.check_output(['/usr/bin/xcrun', 'vtool', '-arch', arch, '-show-build', str(binary)], text=True)
    assert 'minos 11.0' in report, report
print('PASS: version matches source; both architectures target macOS 11.0')
PY
if [[ "$(uname -m)" == arm64 ]]; then
    if arch -x86_64 /usr/bin/true 2>/dev/null; then
        arch -x86_64 "$binary" --self-test
        printf 'PASS: Intel helper self-tests under existing Rosetta (physical Intel Mac still untested)\n'
    else
        printf 'UNTESTED: Intel execution; Rosetta is not installed. No runtime was installed.\n'
    fi
else
    printf 'UNTESTED: arm64 execution needs an Apple silicon Mac.\n'
fi
printf 'PASS: automated helper verification. Manual game/editor checks are in TESTING.md.\n'

python3 "$source_dir/check-package.py" "$source_dir"
