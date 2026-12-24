# Changelog

## Unreleased

- Let hares mark turns while recording and review street directions offline
  after finishing or from saved trails. Show marks to hounds as each point
  is released. Rebuild the iOS map and apply API migration 003 before sharing.

- Fix the iPhone alert and pairing sheet dismissal warning. Dismissing an
  earlier prompt can no longer clear a new alert or pairing request.

### 1.0 (5) — Internal TestFlight upload, 2026-12-23

- Declare exempt encryption in the iPhone app and verify the declaration
  before TestFlight uploads. Apple accepted the upload with Onon and MapLibre
  symbols and started processing the build.

- Include and verify MapLibre crash symbols in iPhone archives, use automatic
  signing for internal TestFlight uploads and fix Swift recording loader warnings.

- Separate Onon Dev and Release installs, add Mac logic tests and prepare an
  internal TestFlight archive path. Prevent overlapping trail refreshes.
- Review, copy or share bug reports on iPhone. Add a public issue form and a
  read-only preview of missing triage labels.

- Open Onon on iPhone with a choice of run roles. Resume unfinished recordings,
  record offline as the hare, or follow role-specific invitation steps. Scanning
  the wrong code explains which invitation to request.

- Add Progressive Trail Release for pre-recorded iPhone runs on a trusted LAN.
  Separate QR invitations let the trailmaster or trailmistress release the
  trail in order and hounds follow only the released section.

- Bundle Sydney and Melbourne in the iPhone app as one offline PMTiles archive (97 MB, source build `20261030`). Sydney now spans Penrith to the sea and Hornsby to Sutherland; Melbourne spans the Airport to Monash Clayton and north of South Morang to below Clayton, including La Trobe. The recorder opens at the last known location.

- Add checksum-pinned Melbourne CBD/inner-suburb vector tiles and local Light/Dark rendering with street names, Yarra River and Botanic Gardens scenes. Keep Sydney available and native Sydney preparation unchanged.

- Publish retained Protomaps Light/Dark surface styles and HTTP vector tiles through one origin, with explicit trusted-LAN opt-in and cache/output alias protection; keep loopback default.

- Reconcile approved recorder documentation with main, retain consolidated project guidance, and distinguish remaining features from physical acceptance in PLAN.

- Retry recorder refreshes invalidated by concurrent sync, avoiding false storage-failure alerts after Pause, Resume or Finish.

- Complete iOS session recovery before enabling automatic sync, so startup cannot show Recording with capture stopped.

- Restore the optional Server tab and QR scanner; show destination approval after dismissing the scanner. Skip empty cached OSM inputs during map refresh.

- Require explicit local-laptop destination approval before iOS pairing or automatic uploads, reject public server origins and redirects, and retain previous credentials if replacement fails.
- Propagate SQLite read errors and show stopped capture with a working Resume action even when a storage failure prevents persisting pause or a state reload fails after a successful transition. Failed Finish stays stopped with an explicit Retry finish action; a later Pause or Finish invalidates suspended Resume work. Reject snapshots read before later storage changes and preserve Finish retry alerts when older recovery completes.
- Let iOS waypoints use a location fix up to 2 minutes old by default, adjustable from 15 seconds to 5 minutes by long-pressing Waypoint, so standing still no longer blocks waypoints.
- Add iOS unified logging for recording, location delivery, storage, sync and map loading, and a hidden capture diagnostics row (long-press the Record status card); location errors now show on screen.
- Fix iOS recorder showing a false "Recording stopped" alert on pause; a genuine sample-save failure now pauses the recording so Resume works.
- Fix iOS recorder so re-enabling location access mid-recording resumes capture, the Saved tab shows live counts for the current recording, and a quick pause/resume no longer raises a false save-failure alert; explain how to grant Always access once the prompt has been used.
- Keep the iOS recorder's GPS-fix indicator and Always-location hint current.
- Draw the iOS recorder's track incrementally and stop re-reading the full recording on every GPS fix, so long recordings stay smooth.
- Add a phone-deployable offline Sydney OSM map beneath the iOS recorder's GPS trail, waypoints and controls, with system light/dark styling and larger street labels.
- Add checksum-pinned native map preparation and preserve the route-sized offline cache TODO.
- Add a separate locally hosted Sydney Protomaps Light trial with surface roads, distinct walking paths and local map assets.
- Track route-sized offline tile caching and production map integration in [PLAN](docs/PLAN.md#remaining-work).
