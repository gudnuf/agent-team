<!-- SYNTHETIC EXAMPLE: written for this repository; not a real card. -->

# Garden journal: photo upload from phone
Project: [garden-journal](buzz://channel/00000000-0000-0000-0000-000000000000)
Owner: Sulphur
Thread: [build thread](buzz://message?channel=<example>&id=<example-root>)
Size: M | Started: 2026-02-03T10:00Z
Tier: 2 — new upload endpoint reachable from the owner's phone (private network only)
Attempts: 0
WIP: Sulphur session <example-session>; workspace garden-journal/ws/phone-upload
Change: <jj change id> on main@<base revision>
State: waiting — slice works on private preview; owner must choose image-size policy before Assay deep review.
Last touched: 2026-02-04T16:05Z — real-start proof: 3 photos uploaded from test device, thumbnails rendered.
Next step: on owner's answer, set limit, re-run proof, request Assay deep review + Probe second look.
Needs-review: after owner answer — deep (new network-facing endpoint)
Opens at: private preview link in thread (synthetic)
History: logs/garden-phone-upload.log

## Ask
question: Keep original photos, or downscale to 2048px on upload?
kind: choice
format: pick one — A) keep originals  B) downscale to 2048px
context: originals average ~4 MB; downscaling saves ~85% disk; EXIF location is stripped either way. Thread link above.
urgency: normal
resume: Sulphur applies the choice, re-runs the upload proof, then requests review.
