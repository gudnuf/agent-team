# Redacted lineage/secrets inventory

Scope: candidate worktree and all of its reachable history. Private Turtle was read for provenance only; it is not part of this candidate. Values are never reproduced here.

| Category | Candidate treatment | Audit/reporting rule |
|---|---|---|
| Nostr private keys (`BUZZ_PRIVATE_KEY`, relay signing keys) | Generated inside runtime state/VM; only env-variable names appear in source. | Report path/category, never a key. |
| Provider and local gateway tokens | Runtime root-owned env files; synthetic fixture value is not a provider credential. | Do not log env-file contents or token-bearing URLs. |
| Database, Redis, object-store passwords | Generated on first start and composed into root-owned env files. | No defaults copied from upstream development compose files. |
| Real owner/agent public keys | None; runtime-generated demo identities only. | Public keys are not secret, but real identities are excluded for privacy. |
| Real hostnames, channels, messages and personas | None; `*.example`, `localhost` and neutral synthetic prompts only. | Check commit messages, diffs and historical blobs as well as source. |
| Turtle host history | Not imported; one read-only canonical revision recorded for lineage. | Do not filter and publish it as a substitute for this new root. |
| Forge archive | Not imported; secondary/incomplete evidence only. | No provenance or completeness claim. |
| Generated artifacts | `.env`, results, demo output and caches ignored. | Inspect staged/reachable files; do not rely on ignore rules alone. |

Audit procedure: enumerate every commit reachable from all refs, scan unique text blobs with secret/private-identity detectors, classify binary/large blobs separately, and save only redacted counts and locations. Review generated Nix files/diffs and inspect the clean clone independently. The final redacted transcript and exact candidate IDs are returned in the task thread, not embedded with any matched value.
