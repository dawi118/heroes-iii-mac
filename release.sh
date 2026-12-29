#!/bin/bash
set -euo pipefail
source_dir="$(cd "$(dirname "$0")" && pwd)"
version="$(cat "$source_dir/VERSION")"
output_dir="${1:-/private/tmp/heroes-v1-release}"
mkdir -p "$output_dir"
staging="$(mktemp -d /private/tmp/heroes-v1-package.XXXXXX)"
disk_stage="$(mktemp -d /private/tmp/heroes-v1-disk.XXXXXX)"
source_stage="$(mktemp -d /private/tmp/heroes-v1-source.XXXXXX)"
trap 'rm -rf "$staging" "$disk_stage" "$source_stage"' EXIT
source_package="$source_stage/HeroesMac-source"
mkdir -p "$source_package"
while IFS= read -r file; do
    [[ -n "$file" ]] || continue
    mkdir -p "$(dirname "$source_package/$file")"
    cp -X "$source_dir/$file" "$source_package/$file"
done < "$source_dir/PACKAGE_FILES.txt"
bash "$source_package/build.sh" "$staging/Heroes III for Mac.app"
cp -X "$source_dir/LICENSE.txt" "$staging/LICENSE.txt"
cp -X "$source_dir/docs/ARTWORK.md" "$staging/ARTWORK.txt"
ditto -c -k --norsrc --keepParent "$source_package" "$output_dir/HeroesMac-source.zip"
ditto -c -k --norsrc "$staging" "$output_dir/HeroesMac-${version}-universal.zip"
ditto --noextattr --norsrc "$staging/Heroes III for Mac.app" "$disk_stage/Heroes III for Mac.app"
ln -s /Applications "$disk_stage/Applications"
cp -X "$source_dir/LICENSE.txt" "$disk_stage/LICENSE.txt"
cp -X "$source_dir/docs/ARTWORK.md" "$disk_stage/ARTWORK.txt"
hdiutil create -volname "Heroes III for Mac" -srcfolder "$disk_stage" -format UDZO -ov "$output_dir/HeroesMac-${version}.dmg"
(
    cd "$output_dir"
    shasum -a 256 HeroesMac-source.zip "HeroesMac-${version}-universal.zip" "HeroesMac-${version}.dmg" > SHA256SUMS.txt
)
printf 'Prepared release assets with online-only help in %s\n' "$output_dir"
