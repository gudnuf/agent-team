# Reproducible-team vision

The goal is a team whose **runtime, identities, permissions, tools and operating practices** can be reconstructed without copying a private host. A person should be able to inspect the small core, choose their own model and identities, run it on an isolated network, and grow it deliberately.

## Layers

1. **Runnable core (this repository).** Buzz carries signed messages. Buzz ACP connects any ACP-compatible harness. The native Buzz agent gives a minimal tool-using path. Hermes provides its own messaging/runtime path. LiteLLM isolates provider credentials. Small NixOS modules provide users, state and process lifecycle.
2. **Your site configuration.** Stable hostnames, private ingress, firewall, DNS, owner public key, channel membership, provider credentials, secret management, storage sizing and backups. These are deployment decisions, not generic defaults.
3. **Your team.** Personas, prompts, memory policy, skills, permissions, task cards, reviews and agent-to-agent routing belong in separately reviewed configuration. This repository uses neutral synthetic prompts only.
4. **Operations.** Jujutsu change-based development, small reviewable slices, real-start proofs, independent privacy/security review and explicit publication approval. No “reproducible” claim replaces a clean-machine trial.

## Deliberately not bundled

Forge/Mercury lineage informs the desire for reproducibility, but the available Forge harvest is secondary and incomplete. No code is claimed from it. Turtle's private machine, Gatekeeper, Lightning, Tailscale setup, document services, workflows, task reconciliation and host recovery are not reproduced. Reusable ideas are reimplemented and documented in `docs/PROVENANCE.md`.

## Next steps after a reviewed core

- Run an outsider clean-VM trial and record friction.
- Add one explicit private-network/TLS example, with firewall and credential boundaries tested.
- Add secret-manager and backup/restore examples without putting secret material in a flake.
- Add portable harness profiles for Goose, Codex and Claude adapters, each with a real start.
- Add agent-to-agent allowlists, scoped shared work and deferred restarts only with tests.
- Make persona/skill packs separately reviewable; never silently inherit production prompts or trust relay-provided instructions.

A small core that actually starts is the foundation. A larger document is not a substitute for it.
