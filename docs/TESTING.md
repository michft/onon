# Testing and code changes

Adapted from the **Hit every surface**, **Test data**, **Verifying**, and
**Taste** sections of Even G2's `AGENTS.md`. This file defines Onon's testing
and change policy, available commands, physical acceptance checks, and dated
validation results. Select checks for the change; the full MVP checklist is
not a requirement for every change.

## Change the behavior at its owning boundary

- Keep complexity at adapter boundaries and domain logic pure where practical,
  in its owning module. HTTP handlers, UI components, and platform adapters
  should delegate to it instead of duplicating behavior.
- Keep changes narrow. Prefer inferred types and avoid `any`. Comments should
  explain a constraint or invariant, not narrate steps, restate names, or record
  change history.
- Preserve the product distinctions in [CONTEXT.md](CONTEXT.md), especially
  immutable Raw Recordings versus editable Trail Overlays. Never weaken
  immutability constraints to make a test or UI change pass.
- Check whether existing documentation becomes inaccurate. Update the affected
  guidance; do not add an implementation narrative for every change.

## Cover every affected surface

Before calling a behavior change done, identify which of these apply:

- **Entry points:** all controls and routes that reach the behavior, not just
  the button or screen used while developing it.
- **Clients:** the web workspace and native iPhone recorder. A shared feature
  needs an explicit decision for each affected client.
- **Contracts:** API schemas, persisted data, and client/server compatibility.
  Keep the API contract in project context and its consumers aligned.
- **Reverse states:** pause/resume, undo/redo, pairing/revocation, and
  interruption/recovery where the feature supports them.
- **Connection modes:** local access, remote access, offline operation,
  reconnect, repeated sync, and more than one device where relevant.
- **Output:** Screen, Blue-Light Print, and Greyscale Print Profiles, including
  actual paper output when the change affects print acceptance.

Report which surfaces were checked and which still need acceptance. A unit
test, browser capture, simulator run, and physical-device run prove different
things; do not substitute one for another.

## Progressive Trail Release checks

Run `pnpm --filter @onon/api test test/runs.test.ts` and the API typecheck.
The injected requests mock database queries. Run the iOS scheme with
`TrailProgressTests`, `RunSessionTests`, `LocationRecorderTests`,
`PairingApprovalTests` and `BundledMapTests`.

On an unpaired phone, check that home shows the three roles and no permission
prompt. Repeat after granting one-time location access and relaunching. Reach the recorder from Hare, return after finishing, and check the
next step for an unsynced trail. Check both invitations, a wrong-role scan,
cancel and back navigation. Check the unfinished recording shortcut after
relaunch, saved trails and server access.

Run `scripts/ios.sh fast` for ordered directions and loop tests. Record an
out-and-back offline. Mark each pass differently, replace one mark, undo it
and mark again. Confirm that Finish opens the ordered directions, then reopen
from Saved trails. Check street names, distance from start, missing coverage
and the distinction between estimated turns and hare marks. Check that a
server without the directions endpoint leaves marked uploads pending.

For acceptance, use an isolated migrated server and three iPhones. Create a
synthetic run as the paired hare. Check separate invitations and an empty
hound view before release. Walk a crossing, retrace and adjacent return leg.
Verify matching waypoints and turn marks appear only on the correct pass. Check poor GPS,
pause, manual preview and confirmation, lock, loss of network, reconnect,
rescan and End. Check hound responses for hidden geometry and metadata.
Verify expired, foreign and hound credentials cannot advance the run.

## iPhone builds and reports

- `scripts/ios.sh fast` runs the same trail and report sources on macOS as
  the iOS target. No simulator, map download or signing needed. The iOS logic
  PR workflow uses this Swift package.
- `scripts/ios.sh test <simulator-UDID>` runs the iOS target with local
  DerivedData. Check the Debug identity, pairing approval and that overlapping
  refresh calls send one request per pending offset.
- In Onon Dev, open an invalid pairing link and dismiss the alert with OK.
  Open the same synthetic local pairing link twice, first cancelling and
  then swiping down. Verify each dismissal returns to the previous screen
  without pairing or a SwiftUI warning about publishing during view updates.
- Run `scripts/ios-symbols.sh <archive>` on a signed archive. Verify both
  UUIDs pass. On a disposable copy, remove the MapLibre dSYM, then try
  substituting the Onon DWARF file. Both checks must fail. Follow the
  [crash symbol instructions](TESTFLIGHT.md#crash-symbols) to test recovery.
- With the [Release archive](TESTFLIGHT.md) and Dev installed on a test device,
  confirm their separate names, icons, URL handlers and empty initial Dev
  state. Pair only Dev to a test laptop, then verify Release is unchanged.
- Start a report on Home, the recorder and both run maps. Check the suggested
  workflow, whitespace-only validation, editing after review, Cancel, Done
  and continued run updates. Use synthetic text. Verify the review contains
  only the selected workflow, versions and entered text. The link must open
  an empty public issue form once merged. Do not post a test issue.
- Check invalid build numbers, an existing archive, missing signing team and
  an unsigned archive fail before export. Inspect the archived privacy
  manifest and offline resources. Verify Apple processing separately.

## Run focused checks

- During iteration, run the smallest existing test file or named test that
  exercises the changed behavior. Extend existing tests before adding suites.
- Before delivery, run relevant package checks and affected-platform builds.
  Do not run repository-wide suites or typechecks unless the user requests
  them. Documentation-only changes need link/content checks, not app builds.
- Use the repo's `pnpm` scripts and installed tools. Do not introduce `vp`,
  `npx tsc`, or Even G2-specific lint rules and test helpers into Onon.

Examples from repository root:

```sh
pnpm --filter @onon/api test test/trail-edits.test.ts
pnpm --filter @onon/web test src/api.test.ts
pnpm --filter @onon/api typecheck
pnpm --filter @onon/web typecheck
```

For iOS checks, select an installed simulator by UDID and use workspace-local
DerivedData according to the workspace guide.
Use [physical acceptance](#physical-acceptance) for background
recording, offline field use, print scale, LED, and printer verification.

## Match proof to the bug

- Logic, data, state, and protocol bugs need the smallest regression test that
  fails for the original defect before the fix, then passes afterward.
- Backend behavior changes ship with focused tests. A backend-only fix with
  no visible surface also needs a short runtime transcript when runtime
  verification is part of the task.
- Purely visual bugs, such as spacing, color, alignment, or layout shifts,
  use before/after captures. Do not add UI tests solely for cosmetic details.
  State or interaction bugs still need behavioral regression coverage.
- Test meaningful logic or observable behavior. Do not assert static markup,
  callback wiring, or implementation details that merely repeat the code.

## Keep tests deterministic

- Await an observable completion signal, such as a resolved operation, a
  persisted result, or an event. Do not add sleeps or hand-written polling
  loops to wait for asynchronous work.
- Control clocks and timers when time is part of the behavior. Assert on
  events, values, and counts rather than wall-clock elapsed time.
- Do not increase per-test timeouts or add retries to conceal a race. Fix the
  synchronization or fixture. A skipped test needs a tracked reason.
- Use existing test and rendering helpers where available. Clean up mounted
  UI, timers, spies, mocks, and resources even when a test fails; reset shared
  mock state so tests do not depend on execution order.
- Browser assertions should wait for observable UI state. Do not synchronize
  tests through animation frames or transition-end events.

## Isolate realistic test data and shared resources

- Exercise realistic states and failure cases; an empty database is not enough
  for a feature that depends on existing recordings, pairing, or overlays.
- Use an isolated fixture or a copy of the necessary data. Never point tests
  at the live database, symlink mutable live data into fixtures, or copy test
  mutations back into the live store. Treat Raw Recordings as immutable.
- Bring secrets or settings into a fixture only when the flow requires them;
  keep them out of commits, captures, and reports.
- Follow the workspace guide for shared-resource ownership and process cleanup.

## Report the evidence

State the exact checks run, their results, the revision they cover, and any
remaining browser, native, device, or physical acceptance gaps. Record a
before/after result for a fix. Do not claim a build, install, launch, passing
test, or merge-ready PR without the corresponding evidence.

## Two-city iPhone bundle — 2026-10-31 (Australia/Melbourne)

Expands Sydney (Penrith–sea, Hornsby–Sutherland) and Melbourne (Airport–Monash
Clayton, north of South Morang–below Clayton) and bundles both in the app.

- Extracted from Protomaps `20261030.pmtiles` (the `20261009` Sydney source is
  no longer published): Sydney 52,256,970 bytes, Melbourne 44,876,980 bytes,
  combined `onon-regions.pmtiles` 96,909,656 bytes (5,713 tiles, MultiPolygon
  region). All three SHA-256 pins match; PMTiles verification passed. Cached
  `scripts/prepare-ios-map.sh` and Melbourne download reran without extracting.
- Web/API typecheck, lint and tests (12), shell syntax and eight HTTP adapter
  tests passed after updating their pinned bounds.
- 32 iOS simulator tests passed, including a new header check that the bundled
  archive covers both city centres.
- Simulator (iPhone 18 Pro, iOS 27.0) with simulated locations rendered
  Melbourne CBD, Penrith and South Morang from the bundle, opening at the
  last known location.
- Signed Release build, strict signature check and install on deadbeef7
  (iPhone 17 Pro, iOS 27.0.1) passed; the device query confirmed the install.
  Physical launch, airplane mode and outdoor use remain unverified.
- Field walk, 2026-11-01, deadbeef7, inside the Melbourne bundle: one
  recording of about an hour, 736 samples, average accuracy 6.7 m, about
  2.0 km at walking pace, three waypoints, finished locally. The user paused it
  for about 24 minutes indoors; samples resumed within 10 m. The phone was
  in a pocket with 5-minute auto-lock. From five minutes after the last
  interaction to each segment's end, sampling continued for 6.8 min (178
  samples, largest gap 23 s) and 23.1 min (270 samples, largest gap 45 s).
  This supports locked-screen recording and pause/resume. Not covered: airplane
  mode, force-close recovery and sync to the laptop.

## Melbourne map validation — 2026-10-31 (Australia/Melbourne)

Source revision `dbd356d4937e794540d8ae4e3469ba2f390d432c` adds Melbourne
region selection above the reviewed HTTP renderer. These are fresh focused checks;
older recorder and HTTP-source results below remain historical.

- Extracted Melbourne CBD/inner-suburb tiles from Protomaps `20261030.pmtiles`:
  27,394,555 bytes, bounds `144.85,-37.95,145.10,-37.70`, zooms 0–15,
  schema 4.15.2, OSM timestamp `2026-10-30T04:00:00Z`. Full regional SHA-256
  matches the pin in `apps/web/src/protomaps-regions.ts`; PMTiles verification
  passed. Cached setup passed; Sydney archive hash stayed unchanged.
- Seven HTTP adapter tests and one surface-style regression passed. Melbourne
  route/selection regression failed before implementation, then passed.
  Web and strict standalone-script typechecks, shell syntax, trial Vite build
  and web production build passed (existing large-chunk advisory).
- Real Melbourne CBD tile `15/29578/20106` through the isolated HTTP adapter
  matched direct archive extraction: 223,938 decoded bytes. Both Light/Dark
  styles identify Melbourne; real archive bounds match the selected region.
- Real browser rendered Melbourne CBD, Yarra River and Botanic Gardens scenes:
  24 requests, all on the same loopback origin with status 200; zero console
  errors/warnings. Captures: [CBD](images/MELBOURNE-CBD.png) and
  [Yarra](images/MELBOURNE-YARRA.png). Owned browser/test servers were stopped.
- Cached native-map preparation with `ONON_PROTOMAPS_REGION=melbourne` still
  generated the original Sydney bundle; its archive checksum matched Sydney.
- Review follow-up `451b917bd82ee08635248075d646d1e76a67f7ee` adds shared
  Node.js 24+ preflight to download/start entrypoints. Simulated unsupported-Node
  rejection failed before the fix, then passed before imports or output creation.
  Eight adapter/CLI tests, strict script types, shell syntax and real cached
  Melbourne preparation passed. App/rendering source is unchanged by this fix;
  earlier browser/build evidence above was not rerun for the preflight change.
- Independent read-only source review passed with no actionable findings.
  Native iPhone bundle remains Sydney; no device install, shared-server restart
  or Melbourne native offline-download acceptance is claimed.

## Recorder publication validation — 2026-10-23 (Australia/Sydney)

Inherited evidence from recorder publication, not tests/builds rerun by the
subsequent documentation-only PR. Final native source revision:
`91f54969734317da2bfa2be502f7c7cb77c6e475` (PR #3 head), integrated into `main`
by `f7245c0f76864763716ac56bb30d12367bd728ed`.
The 31 iOS tests and generic iPhone Release build cover that final native source.
API/web tests, typechecks and production builds were run earlier in the same
publication stack; their TypeScript source and package files are unchanged
between initial publication revision `0a873b4f87ae41506804009a5656abc4e9be5b74`
and the final native revision. They were not rerun for the later recorder fixes.

- `pnpm typecheck` and `pnpm test` passed: API 6 tests, web 6 tests.
- API TypeScript and web production builds passed. Vite reports its existing
  large-chunk advisory.
- iOS simulator build and all 31 unit tests passed on iPhone 17 Pro Max,
  iOS 26.5. Regression coverage includes pause/finish races, sample and pause
  write failures, successful Pause/Resume/Finish transitions followed by read failures,
  stopped Finish retry after write failure or a concurrent refresh,
  suspended Resume superseded by Pause or successful/failed Finish,
  background refresh ordering, superseded sample-recovery alerts, and startup
  recovery protected from early sync, transition refresh retried after concurrent sync,
  explicit pairing approval, local-origin restrictions, and redirect rejection.
- Ten recovery regressions failed before their corresponding fixes, then
  passed after reconciling persisted state, ordering refresh publication and
  retaining explicit Finish retry identity.
- iOS Release build for generic physical iPhone architecture passed with code
  signing disabled; this is build evidence, not device installation or field
  acceptance.
- Shell syntax checks, all three map-style JSON parses, and six cache-selection
  checks passed; empty PBF files are skipped without rejecting empty OCI markers.
- Simulator screenshots in `docs/images/` show the bundled map, recording
  diagnostics, waypoint menu, destination approval, restored Server/QR navigation,
  and stopped Finish retry. Scanner presentation was checked; physical QR
  decoding remains unverified because the simulator has no camera.
  GPS fixes and the temporary Finish-write fault were simulated; the fault was
  removed after verifying successful retry.
- Shared containers were not restarted or rebuilt. Physical GPS/background
  capture, real-laptop pairing/upload, and paper checks were not repeated.

## Completed machine validation — 2026-07-21

These are historical results, not evidence for the current revision.

- Apple ARM64 container image pulls and application image build passed.
  PostgreSQL 17, TileServer GL 5.6, Planetiler 0.10.1, and Web/API ran as ARM64
  Apple containers.
- Sydney map build passed: bounds `151.00,-34.04,151.33,-33.70`, zoom 0–14,
  451 vector tiles, 22 MB, with a version manifest and atomic active symlink.
- Live pairing, token exchange, idempotent upload, immutable raw samples,
  Trail Overlay derivation, bad-section removal, undo/redo, waypoint add/move,
  Direction Arrow add/move/flip, manifest delivery, and PDF export passed.
- The 20 GB Apple-managed PostgreSQL volume retained data through restart;
  backup, staged restore, and clean bootstrap passed.
- All three web profiles rendered from local vector tiles in a real browser.
  Local styles, tiles, and fonts returned 200 with no console errors/warnings.
- Three generated PDFs were confirmed as single-page A4 portrait/landscape and
  rendered to PNG for visual inspection after the final legend change. All
  profiles included Trail, circle-dot Waypoint, Direction Arrow, legend, scale
  bar, north arrow, and attribution.
- Swift packages resolved; the SwiftUI app built, installed, and launched in
  the simulator. SQLite migration and paused-recording write protection passed;
  background-location declarations and MapLibre runtime linkage were verified.
  API tests: 6. Web tests: 4. iOS tests: 6.
- Machine fixtures were removed, leaving the application database clean at the
  time. Physical iPhone lock/sleep, airplane-mode field use, and paper/LED
  acceptance remained pending.

## Automated and machine checks

The full MVP checklist below is available when repository-wide validation is
requested. For ordinary changes, follow the focused-check policy above and
select only the relevant commands. Run commands from repository root:

```sh
pnpm install --frozen-lockfile
pnpm typecheck
pnpm test
pnpm --filter @onon/web build
pnpm --filter @onon/api build
bash -n scripts/*.sh
bash scripts/test-refresh-cache.sh
jq empty infra/tileserver/config.json infra/tileserver/smoke-config.json infra/tileserver/styles/*.json
```

iOS:

```sh
scripts/prepare-ios-map.sh
xcodebuild -project apps/ios/Onon.xcodeproj -scheme Onon \
  -derivedDataPath .local/DerivedData \
  -destination 'id=<simulator UDID>' test
```

Select an installed simulator UDID with `xcrun simctl list devices available`;
follow the workspace guide before using shared devices.
Package resolution, simulator build/install/launch, all unit tests, SQLite
migrations, background location declarations, and MapLibre runtime linkage
must pass.

Apple Container Phase 0 covers ARM64 image availability, Planetiler startup,
managed PostgreSQL-volume persistence through container recreation, vector tile
serving, all three styles, and a `2480x3508` A4 raster render.

## Physical acceptance

These require target hardware/materials and cannot be proved by simulator:

- Install through Xcode on target iPhone.
- Record outdoors for at least ten minutes with iPhone locked.
- Pause, resume, force-close/reopen recovery, and finish confirmation.
- Download overview/detail areas, record in airplane mode, then sync later.
- Retry same sync and confirm one Raw Recording exists.
- Print A4 at each recommended scale; measure scale and crop.
- Review blue-light profile under target LED light.
- Print greyscale profile on target greyscale printer and confirm classes remain distinct.

Record printer, paper, LED, iPhone/iOS, and observed failures before changing
fixed profiles or background-location policy.

## Implementation conventions

- Keep client mutations behind the owning API client and authorization on the
  server. UI availability is not an authorization check. Extend rejection and
  permission tests when changing a protected operation.
- Server features belong in domain modules or services. A transport handler
  decodes input, calls the owning behavior, and maps results or errors; avoid
  embedding business rules in HTTP routes.
- Reusable UI components own their look. Use existing variants or extend them
  for a reusable concept; keep feature-specific appearance in that feature.
  Layout belongs on the parent rather than in unrelated component overrides.
- Follow existing tracing and logging conventions, keeping useful operation
  names stable. Do not add framework-specific helpers solely to imitate another
  repository.
- Respect frame time and battery use. Avoid continuously repainting animations
  or unnecessary map redraws; a stale status or dropped frame is a product bug.

PRs that change layout, UI, or product flow include images or videos. Organize
PRs around requested merge groups; stack dependent groups rather than opening
one PR per finding by default.

## Protomaps trial checks

### HTTP source validation — 2026-10-23 (Australia/Sydney)

Code revision `cbb9c71a1c93993b1f0b1e4c862134eb3cffb733` adds HTTP serving and
canonical output/cache separation above implementation `f9e3d191`.
Follow-up source `21aa697339604cac65ec7437cac1461dced451b0` rejects root and
unrelated-directory output aliases. Configuration-only regressions failed before
this fix; six adapter tests, strict script types and shell syntax passed afterward.
The HTTP/rendering paths are unchanged from the runtime/browser evidence below.

- Six HTTP adapter tests passed using temporary copies of real retained assets;
  the output-symlink regression failed before its fix, then passed.
- Web typecheck and strict standalone script typecheck passed. Trial Vite build
  passed with the existing large-chunk advisory. The implementation's existing
  surface-style test and web production build also passed before the path fix;
  those web source files were unchanged by the path fix.
- Isolated real PMTiles upstream check passed: proxied zoom-0 tile was
  byte-identical to direct archive extraction (93,230 decoded bytes). Both styles,
  TileJSON, viewer and 28 local resources loaded; raw archive endpoint rejected.
- Browser render and CBD/harbour/park scene switches passed: 30 recorded requests
  returned 200, all from the same loopback origin, with zero console errors or
  warnings. [HTTP map capture](images/PROTOMAPS-HTTP.png) shows the actual viewer.
  T3 snapshots timed out twice; isolated Playwright fallback supplied this proof.
- Shared containers, LAN deployment, native downloader/device and field acceptance
  were not exercised. Fixed archive bounds remain unchanged.

HTTP source checks (Node.js 24, after installing workspace dependencies):

```sh
node --test scripts/protomaps-http.test.mts
# Optional: test publication with copied real retained resources instead of fixture assets.
ONON_PROTOMAPS_TEST_CACHE=/absolute/path/to/protomaps-trial \
node --test scripts/protomaps-http.test.mts
```

The adapter tests cover explicit LAN configuration, canonical cache/output
separation, root/unrelated output rejection, retained-file preservation, filtered Light/Dark
styles, shared HTTP resource URLs, route isolation and compressed upstream tiles.
Fixtures use temporary copies and ephemeral loopback servers, never a live cache
or shared service. Production startup itself does not fetch missing assets.

Run `pnpm --filter @onon/web typecheck`, `pnpm --filter @onon/web test -- src/protomaps-style.test.ts` and `bash -n scripts/{download,start}-protomaps-trial.sh`. The starter performs the trial production build. The regression test evaluates MapLibre filters for streets, both carriageways, paths, tunnels, ferries and labels.

The viewer's Content Security Policy restricts map connections and images to local resources. Verify a fresh browser load, then pan, zoom and switch CBD/harbour/park scenes with no failed requests. This proves independence from external services while the local servers run. It does not prove airplane-mode operation on iPhone or browser caching after the servers stop.
