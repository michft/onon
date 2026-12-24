#!/usr/bin/env bash
# Only testflight BUILD --upload may send an existing signed archive to Apple.
set -euo pipefail
cd "$(dirname "$0")/.."

fail() { echo "$*" >&2; exit 1; }
usage="Usage: scripts/ios.sh fast | test SIMULATOR_UDID | archive BUILD_NUMBER | check-archive BUILD_NUMBER | testflight BUILD_NUMBER [--upload]"
[[ $# -ge 1 ]] || fail "$usage"
case "$1" in
  fast) [[ $# == 1 ]] || fail "$usage"; exec swift test --package-path apps/ios ;;
  test|archive|check-archive) [[ $# == 2 ]] || fail "$usage" ;;
  testflight) [[ $# == 2 || ($# == 3 && $3 == --upload) ]] || fail "$usage" ;;
  *) fail "$usage" ;;
esac

map=.local/onon/ios-map/Protomaps
for resource in onon-regions.pmtiles light.json dark.json; do
  [[ -s "$map/$resource" ]] || fail "Missing $resource. See apps/ios/README.md for offline map setup."
done
compgen -G "$map/streets/*.json" >/dev/null || fail "Missing street index. Run scripts/prepare-ios-map.sh."
xcode=(xcodebuild -project apps/ios/Onon.xcodeproj -scheme Onon
       -disableAutomaticPackageResolution -derivedDataPath "$PWD/.local/DerivedData")

if [[ $1 == test ]]; then
  [[ $2 =~ ^[A-Fa-f0-9-]{36}$ ]] || fail "$usage"
  exec "${xcode[@]}" test -configuration Debug -destination "platform=iOS Simulator,id=$2" \
    -parallel-testing-enabled NO -only-testing:OnonTests
fi

[[ $2 =~ ^[1-9][0-9]*$ ]] || fail "$usage"
if [[ $1 != check-archive ]]; then
  [[ ${ONON_TEAM_ID:-} =~ ^[A-Z0-9]{10}$ ]] || fail "Set ONON_TEAM_ID to your Apple team ID."
  xcode+=("DEVELOPMENT_TEAM=$ONON_TEAM_ID")
  name=Onon
else
  xcode+=(CODE_SIGNING_ALLOWED=NO)
  name=Unsigned-Onon
fi
archive="$PWD/.local/archives/$name-$2.xcarchive"
if [[ $1 == testflight ]]; then
  [[ -d "$archive" ]] || fail "Missing signed Release archive for build $2."
else
  [[ ! -e "$archive" ]] || fail "Archive already exists. Use a new build number."
  "${xcode[@]}" archive -configuration Release -destination 'generic/platform=iOS' \
    -archivePath "$archive" CURRENT_PROJECT_VERSION="$2"
fi
app="$archive/Products/Applications/Onon.app"
read_info() { /usr/libexec/PlistBuddy -c "Print :$1" "$app/Info.plist"; }
[[ $(read_info CFBundleIdentifier) == au.local.onon && $(read_info CFBundleDisplayName) == Onon &&
   $(read_info CFBundleVersion) == "$2" && $(read_info CFBundleURLTypes:0:CFBundleURLSchemes:0) == onon &&
   $(read_info CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconName) == AppIcon ]] || fail "Unexpected release identity."
[[ $(plutil -extract ITSAppUsesNonExemptEncryption raw -expect bool "$app/Info.plist") == false ]] ||
  fail "Expected the reviewed export compliance declaration. See docs/TESTFLIGHT.md."
[[ -f "$app/PrivacyInfo.xcprivacy" ]] || fail "Missing privacy manifest."
cmp "$map/onon-regions.pmtiles" "$app/Protomaps/onon-regions.pmtiles"
diff -qr "$map/streets" "$app/Protomaps/streets"
if [[ $1 != check-archive ]]; then
  codesign --verify --deep --strict "$app"
  team=$(codesign -dv "$app" 2>&1 | sed -n 's/^TeamIdentifier=//p')
  [[ "$team" == "$ONON_TEAM_ID" ]] || fail "Archive team mismatch."
else
  echo "Unsigned build check only. Cannot distribute this archive."
fi
scripts/ios-symbols.sh "$archive"
if [[ $1 == testflight ]]; then
  options=apps/ios/TestFlight.plist
  [[ $(plutil -extract testFlightInternalTestingOnly raw "$options") == true ]] || fail "Internal testing only."
  [[ $(plutil -extract uploadSymbols raw "$options") == true ]] || fail "Include debug symbols."
  [[ $(plutil -extract signingStyle raw "$options") == automatic ]] || fail "Expected automatic signing."
  [[ $(plutil -extract manageAppVersionAndBuildNumber raw "$options") == false ]] || fail "Preserve the archive build number."
  if [[ ${3:-} == --upload ]]; then
    upload_options=$(mktemp "$PWD/.local/UploadOptions.XXXXXXXX")
    trap 'rm -f "$upload_options"' EXIT
    plutil -convert xml1 -o "$upload_options" "$options"
    plutil -insert teamID -string "$team" "$upload_options"
    xcodebuild -exportArchive -allowProvisioningUpdates -archivePath "$archive" -exportOptionsPlist "$upload_options" \
      -exportPath "$PWD/.local/exports/Onon-$2-upload"
    exit 0
  fi
fi
echo "Verified local archive $archive. Nothing uploaded."
