#!/usr/bin/env bash
# Verify the two device binaries in an Onon archive. Only --install adds symbols.
set -euo pipefail
fail() { echo "error: $*" >&2; exit 1; }
[[ $# == 1 || ( $# == 2 && $2 == --install ) ]] || fail "Usage: ios-symbols.sh ARCHIVE [--install]"
archive=${1:?Missing archive path}
app="$archive/Products/Applications/Onon.app"
framework="$app/Frameworks/MapLibre.framework"
symbols="$archive/dSYMs"
target="$symbols/MapLibre.framework.dSYM"

uuids() {
  xcrun dwarfdump --uuid "$1" | awk '/^UUID: / { print $2, $3 }' | LC_ALL=C sort
}

check_pair() {
  local binary="$1" dwarf="$2" expected actual
  [[ -f "$binary" && -f "$dwarf" ]] || fail "Missing binary or symbols for ${binary##*/}: $dwarf"
  expected=$(uuids "$binary")
  actual=$(uuids "$dwarf")
  [[ -n "$expected" && "$actual" == "$expected" ]] || fail "UUID mismatch for ${binary##*/}: $actual vs $expected"
  echo "Verified ${binary##*/} dSYM $actual"
}

check_pair "$app/Onon" "$symbols/Onon.app.dSYM/Contents/Resources/DWARF/Onon"
if [[ ${2:-} == --install && ! -e "$target" ]]; then
  # MapLibre publishes device symbols separately from the SwiftPM binary.
  version=6.27.0
  digest=fbbd19dfdd8d48cc2dc5f040daa7acdafb1aa84f977d51a0223169abc948004c
  [[ $(plutil -extract CFBundleShortVersionString raw "$framework/Info.plist") == "$version" ]] ||
    fail "Update the pinned MapLibre device symbols for the new SDK version."
  cache="$(cd "$(dirname "$0")/.." && pwd)/.local/symbols"
  mkdir -p "$cache"
  zip="$cache/MapLibre-$version.zip"
  tmp=$(mktemp -d "$cache/stage.XXXXXXXX")
  trap 'rm -rf "$tmp"' EXIT
  if [[ ! -f "$zip" ]]; then
    curl --fail --silent --show-error --location --retry 2 --proto '=https' --proto-redir '=https' \
      -o "$tmp/device.zip" "https://github.com/maplibre/maplibre-native/releases/download/ios-v$version/MapLibre_ios_device.framework.dSYM.zip"
    zip="$tmp/device.zip"
  fi
  [[ $(shasum -a 256 "$zip" | awk '{print $1}') == "$digest" ]] || fail "MapLibre dSYM checksum mismatch: $zip"
  if [[ "$zip" == "$tmp/device.zip" ]]; then
    mv "$zip" "$cache/MapLibre-$version.zip"
    zip="$cache/MapLibre-$version.zip"
  fi
  ditto -x -k "$zip" "$tmp"
  bundle="$tmp/MapLibre_ios_device.framework.dSYM"
  dwarf="$bundle/Contents/Resources/DWARF"
  mv "$dwarf/MapLibre_ios_device" "$dwarf/MapLibre"
  check_pair "$framework/MapLibre" "$dwarf/MapLibre"
  mv "$bundle" "$target"
else
  check_pair "$framework/MapLibre" "$target/Contents/Resources/DWARF/MapLibre"
fi
