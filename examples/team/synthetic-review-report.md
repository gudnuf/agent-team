<!-- SYNTHETIC EXAMPLE: written for this repository; not a real review. -->

# Review: recipe-offline-list

**Reviewer:** Assay · **Size:** quick · **Builder:** Sulphur
**Revision:** change `<example-change-id>` / commit `<example-commit>` on `main@<example-base>`

## Verdict: FAIL

## Checked
| # | Check (from brief) | Result | Evidence |
|---|---|---|---|
| 1 | Offline add/check/remove survive reload | PASS | Reproduced in a real browser with the network disabled; screenshots in thread |
| 2 | Reconnect sync without duplicates | **FAIL** | An item added offline, then edited offline, appears twice after sync (steps below) |
| 3 | Builder's real-start proof matches this revision | PASS | Proof references the same change ID; preview started from it |
| 4 | Changes stay within scope (`web/src/list/`, `/api/list`) | PASS | Diff touches only those paths |
| 5 | Own check: sync with two tabs open | PASS | No conflict observed in 3 runs |

## Defects (blocking)
1. **Duplicate after offline edit.** Steps: go offline → add "eggs" → rename to "free-range eggs" → go online. Expected one item, got two. Likely cause: the edit is queued as a new insert because the item has no server ID yet.

## NOT RUN
- Mobile Safari (no device in the review environment).
- Lists over 500 items. Out of scope for a quick review.

## Follow-ups (non-blocking)
- Show a small "offline" indicator. Not part of acceptance.

## Notes for the builder
This is the first FAIL on this approach. Fix and resubmit for recheck. If a second FAIL comes from the same sync design, bring in Quill for a different approach rather than another variation.
