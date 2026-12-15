# Security and secrets

- This snapshot was published after an independent review of the exact code and explicit owner approval. That covers publishing this repository only. Nothing here authorizes exposing a deployment of it publicly.
- Runtime secrets are generated locally or read from root-owned files. Nix configuration contains **paths**, never secret values. A Nix path literal referring to a secret would copy it to the world-readable store; do not do that.
- The relay requires membership and uses an owner public key. Agent inbound gates default to owner-only. Hermes receives only its generated local model-gateway credential, not the upstream provider credential.
- Host ports are loopback-only. A private network and TLS are required for remote machines. No NAT traversal, public ingress or certificate automation is silently enabled.
- Each ACP harness gets a Unix user, home and systemd restrictions. Agents still execute tools and process untrusted content; limit filesystem/network permissions and review tool access for your threat model.
- Native Hermes' own module supplies additional service behavior. Review its pinned version before relying on its sandbox or bundled plugins.
- Image index digests and Nix input hashes are pinned. Registry signatures and a complete software bill of materials are not yet verified. No claim of reproducible byte-for-byte upstream images is made.
- Public keys, random local database passwords and synthetic test placeholders are not private secrets. Real private keys, bearer/API tokens, generated passwords, token-bearing URLs, private hostnames, channel IDs and private messages must never enter source or commit messages.

## Response and rotation

No automated rotation or incident-response system is included. To rotate, stop the affected runtime through your host's reviewed operations process, replace its runtime credential, update relay membership as needed, and test with a synthetic channel. Treat backups and logs as sensitive. Do not delete or rewrite a production history as a substitute for credential revocation.

## Publication checklist

Before any public exposure: review every reachable historical blob (not only the worktree), rerun clean-clone evaluation/start, complete independent Deep review, review upstream licenses/notices and image provenance, remove private metadata, and obtain explicit owner approval. A secret scan is supporting evidence, not proof that publication is safe.

For this snapshot, the historical-blob review, the clean-checkout start, the independent review and the owner approval were done. The full review of upstream licenses, notices and image provenance was not; see [known limits](LIMITS.md).
