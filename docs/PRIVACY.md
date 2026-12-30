# Privacy

Onon records precise location history. Treat the iPhone database, PostgreSQL volume, exports, and backups as sensitive.

## MVP data flow

- Raw GPS samples are written to the iPhone first.
- A completed recording transfers only to the paired local laptop server.
- Scanning a pairing QR does not transfer data. The phone first displays the
  destination and asks permission to pair and enable automatic uploads; Cancel
  preserves the existing destination. Unapproved stored destinations cannot upload.
- The iPhone retains its raw copy after server confirmation.
- Map source data comes from OpenStreetMap; Onon does not upload recordings to OpenStreetMap.
- No Onon account, cloud sync, analytics, advertising, or telemetry exists in the MVP.

## Run sharing

Run invitations grant access to anyone holding the code. Protect the leader
code like a password. It grants full trail visibility and release control.
The hound code grants only the published trail and its released marks.
A turn mark can indicate the next direction at the end of the visible path.
The hare’s full street list stays on the recording phone. Joining alone never pairs a
recorder. The server stores token hashes and the released sample count.

A leader's GPS fixes stay on that phone. The released line end and update
timing can still suggest the leader's whereabouts. Hounds receive no participant
markers, motion data, recording times or hidden coordinates. The run uses the
original trail, including its start and finish. Check for sensitive locations
before sharing. Closing a run cannot recall copies already received.

## Bug reports

The iPhone builds a draft in memory from a workflow, app name, version, build,
iOS version and the reporter’s own words. It attaches no automatic location,
recording, device ID, server address, QR code, screenshot or log. Free text
can contain private information. Review it before sharing. Copy uses the
local clipboard with a five-minute expiry. Recipients can keep their copies.
The GitHub link contains only the template name. Submitting that form publishes
the report publicly. Onon does not post it or require a GitHub login to share.

## Operator responsibilities

- Use a trusted local network.
- Keep the Mac login and disk encryption enabled.
- Store backup files on encrypted storage.
- Revoke a paired device if the phone is lost.
- Delete exports manually when no longer needed; export cleanup never deletes raw recordings.

Moving the server online requires a new security/privacy review before exposing any endpoint.
