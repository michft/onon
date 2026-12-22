# Internal iPhone beta

Run and Test use Debug. Archive uses Release. The shared Onon scheme keeps
the same product name for the test host. Debug installs as Onon Dev with a
purple icon, bundle ID `au.local.onon.dev` and deep link `onon-dev://pair`.
Release keeps the teal Onon identity `au.local.onon` and `onon://pair`.
Both accept printed laptop pairing codes in the original format after
confirmation. Each has its own recordings, preferences and Keychain access.
Pair Dev with an isolated test laptop. Pairing both to one server still sends
both sets of finished recordings there.

## Prepare locally

1. Follow the [iPhone requirements](../apps/ios/README.md#requirements).
   For a workspace, reference the prepared **two-city** map read-only.
   Confirm `onon-regions.pmtiles` is present. Do not rebuild through a symlink.
2. Run the [local checks](TESTING.md#iphone-builds-and-reports). Choose a
   new positive build number for each upload. The version comes from
   `MARKETING_VERSION`, the build from `CURRENT_PROJECT_VERSION`.
3. Run `scripts/ios.sh check-archive 5` for an unsigned Release rehearsal.
   The script checks app identity, URL scheme, icon, manifest and map archive.
   It refuses to overwrite a previous archive. Output stays under
   `.local/archives/Unsigned-Onon-5.xcarchive`.
4. For a signed candidate select the correct Apple team in Xcode, make sure
   the signing certificate and provisioning profile match, and set
   `ONON_TEAM_ID` in your local shell. Keep signing material outside Git.
   If the cached profile and certificate disagree, resolve provisioning
   with the team owner before continuing. A device-signed app by itself
   does not establish distribution eligibility.

   ```sh
   scripts/ios.sh archive 5
   scripts/ios.sh testflight 5
   ```

   The second command checks the signed archive, build number, team and
   internal-only export option locally. Neither command uploads. Open
   `.local/archives/Onon-5.xcarchive` in Organizer to inspect the archive.

## Export compliance

Onon and its current MapLibre dependency rely on iOS for encryption.
The app declares [ITSAppUsesNonExemptEncryption](https://developer.apple.com/documentation/bundleresources/information-property-list/itsappusesnonexemptencryption)
as Boolean false in [Info.plist](../apps/ios/Onon/Info.plist). The archive
and TestFlight checks verify this value in the built app. Review the
declaration and check together if the app or its libraries change how they
use encryption.

## Crash symbols

The shared scheme runs [ios-symbols.sh](../scripts/ios-symbols.sh) after
Archive. It downloads the separate device dSYM from the
[MapLibre iOS release](https://github.com/maplibre/maplibre-native/releases/tag/ios-v6.27.0)
on first use and verifies the SHA-256 digest even on cache hits in
`.local/symbols/`. Update the pinned version and digest with the SDK.
The command-line archive and TestFlight checks require matching UUIDs and
architectures for both Onon and MapLibre. Run the check before distributing
through Organizer too, since Xcode can report success despite a failed
post-action.

To recover missing MapLibre symbols, copy the archive and run
`scripts/ios-symbols.sh /path/to/copy.xcarchive --install`. Omit
`--install` for a read-only check. Existing mismatched symbols are never
overwritten. Repairing a local copy leaves any previous Apple upload unchanged.

## Separate approval for upload

Confirm the team owns the explicit Release identifier, has an App Store
Connect app record, upload permissions, valid distribution signing and
current agreements. Review the privacy report including MapLibre, precise
location handling, diagnostic feedback, export compliance, beta instructions
and the internal tester group. Check that the build number is unused.
Confirm whether an existing group automatically receives new builds.

Only with publication approval, run `scripts/ios.sh testflight 5 --upload`.
The script adds the verified signing team to a temporary copy of
[TestFlight.plist](../apps/ios/TestFlight.plist) and uses automatic signing
with `-allowProvisioningUpdates`. It includes symbols, limits distribution to
internal testing and keeps the chosen build number. This path cannot
serve external testers or an App Store release. Use the build number from
your archive in every command. CI never uploads.

Check [Apple’s build status](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/)
and [TestFlight](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/)
for processing, group availability, installation and feedback separately.
Use synthetic routes. TestFlight shares the Release identity. Back up important
recordings before replacing an existing install. If a beta fails, stop
distribution of the affected build and provide a verified replacement.
