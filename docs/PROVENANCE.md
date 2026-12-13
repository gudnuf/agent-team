# Lineage and provenance

This is a **fresh curated new-root derivative**. It has no Turtle ancestor and no filtered host history. Canonical private Turtle was reconciled read-only at `3ba1a1ae84993cb6f593f58a16b6103c4f2855e7` before implementation. No canonical file was edited and no history was rewritten.

| Candidate area | Source revision/path | Source blob at recorded revision | What changed |
|---|---|---|---|
| Relay/secrets | Turtle `buzz-home.nix` | `42d56938fdb6679662f3a57f7fb3ebe54c80d993` | Reimplemented smaller generic module; removed Tailscale, host identity, Git-hook secret and multi-community behavior; added explicit first-owner bootstrap; pinned Postgres/Redis digests. |
| Harness | Turtle `buzz-agents.nix` | `a7b8ddd3bd9acf84e60ecb96578b17aeaa3867d7` | Reduced to per-user ACP/native-agent processes, owner-only gate and basic sandbox; removed roster, profiles, skills, refresh and operational policy. |
| Hermes | Turtle `hermes-sal.nix` | `e7704305a4585a3b42f16d92d3e1eb0f23368659` | Reimplemented neutral runtime-only Hermes configuration using upstream module; removed cutover, real channel/pubkeys, production model and all personas/memory. |
| Gateway | Turtle `llm-gateway.nix` | `3454a3aa6e954c0ea5460b402144ea27bb5d48a0` | One generic OpenAI-compatible deployment, local master credential, loopback binding and no provider pool or private routes. |
| Buzz package | Turtle `buzz-acp.nix` | `812d2ec6679f0cdaaf0910d4fef2e218b2457f07` | Unmodified upstream Buzz release build; all private patches/card tools excluded; CLI, ACP, native agent, MCP and admin built. |
| Isolated-start concept | community-setup `tests/hermes-sal/{start,real-relay-render,buzz-relay}.nix` and `tests/buzz-cocreate/{images,image-set,boot-vm}.nix` | Secondary workspace, not canonical | Reimplemented a disposable local-only VM and deterministic model; no production relay, real identity, paid inference, patch or workspace export. |

Source-blob note: the Hermes and Buzz-package blob IDs above were read directly from the recorded canonical commit on 2026-12-12. Mixed rollout worktrees and old Forge material are not canonical sources. The Forge harvest is explicitly incomplete; no Forge source or text is included.

## Upstream pins

- Buzz 0.3.0 source `75d38b6c2d5f357348288ded8c15aba15f765ea5`, `relay-v0.3.0`, Apache-2.0; relay image index digest `sha256:84f34c5b801192665b1a05939518d746f25184babf4d6e927d0de7e12e9c5674`.
- Hermes v1.0.0 source `2e0157dd930767521e3f9ed1a7f61a7b59a0576d`; its pinned NixOS module and package are consumed without modification. See upstream license in the locked source.
- LiteLLM from Nixpkgs `f13cc2263db2091fb4650f8029eb334455cbde33` (package 1.108.0 at the time of implementation).
- Base Nixpkgs `624af665418d3c65d544145b4d34ad696439570e`; all transitive hashes are in `flake.lock`.
- OCI index digests are in `modules/relay.nix`; corresponding linux/amd64 archive hashes are in `tests/images.nix`. The production relay pulls the digest; only the VM loads archives.

The public upstream dependencies retain their own licenses and notices. This repository does not vendor their full sources. A release still needs complete third-party license and image-provenance review.
