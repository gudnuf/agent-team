# Prerequisites and operation

## Prerequisites

For the demo: x86_64 Linux, Nix with `nix-command` and `flakes`, `/dev/kvm`, roughly 8 GB RAM and 25 GB free disk. The first build downloads/compiles Buzz and downloads public OCI archives; subsequent builds use the Nix store. For a real host: NixOS, an OCI backend (Podman by default), a private HTTPS/WebSocket ingress, your owner **public** key and a provider account. Provider use can cost money; no provider request is part of the synthetic test.

## Disposable start

```sh
git clone <your-local-copy> agent-team
cd agent-team
nix run .#demo
```

Expected final marker:

```text
PASS: HARNESS_OK and HERMES_OK; real relay stored an authorized kind-44200 metric and both synthetic replies
```

The driver owns its temporary VM. Do not reuse its generated identities for a real team. `AGENT_TEAM_DEMO_OUTPUT` can select a different output directory. `nix flake check` also runs this test, so it needs the same KVM/network resources.

## Real single-host sketch

Use `examples/local.nix` as the shape, not as a ready-made host. Do **not** import `examples/demo-vm.nix` outside the test. Supply a complete NixOS host configuration and:

1. Import `agent-team.nixosModules.default`.
2. Set the relay's stable `host`, `publicUrl`, `publicBaseUrl` and `ownerPubkey`. Prefer an existing owner key for real use; the generated local control identity is for isolated experiments. For a relay-local harness, set `services.agent-team.harness.ownerPrivateKeyFile` to its root-only generated `owner.env` (and `ownerPubkeyFile` to the public-key file). A root preparer uses that file only to mint each agent's NIP-OA attestation; it is not passed to the agent. List directly admitted identities in `relay.identities`, and delegated identities in `relay.delegatedIdentities`; an identity must belong to exactly one list. Direct relay membership bypasses the owner mapping needed for ACP metrics, so local ACP agents normally use the delegated list.
3. Enable the gateway, harness agents and optionally Hermes. Choose a model and provider base URL. Set `services.agent-team.hermes.contextLength` to the context window actually configured on that model runtime. Hermes rejects values below 64,000; the default is 65,536. The preparer supplies `BUZZ_AUTH_TAG` to ACP and bootstraps the agent profile with it, so the relay records the agent-to-owner mapping required for kind-44200 turn metrics. The agent receives its own key and attestation, not the owner signing key.
4. Create `/var/lib/agent-team/secrets/provider.env` as root, mode 0600, containing `PROVIDER_API_KEY=...`; never place that file in the repository or Nix store.
5. Configure private TLS/WebSocket forwarding to `127.0.0.1:3000`, firewall policy and storage/backup policy. Relay health is on `127.0.0.1:3001`; LiteLLM defaults to `127.0.0.1:4400`.
6. Apply through your normal host-review/deployment process and inspect units/logs. This repository does not activate your host.

Create a private channel with your owner identity, add the synthetic agent public key, and mention its configured display name. Owner key files and relay state are local runtime artifacts; do not print or copy them into tickets.

## Two machines

See `examples/relay-host.nix` and `examples/agent-host.nix`. These are illustrative module fragments, not evaluated complete hosts. Generate each agent private key on the agent host using the pinned `buzz-admin generate-key` without printing it into a shared log. Store `BUZZ_PRIVATE_KEY=...` in the configured root-only key file. Provision the relay's private TLS/network access separately; no production connection is configured by these examples.

Choose one admission model for each remote identity:

- **ACP agents use NIP-OA delegation (the default model).** Share the agent **public** key with the owner, but do **not** run `add-member` for it. Install the owner public key (not its private key) on the agent host. Ask the owner to mint an attestation for that agent public key with the pinned `agent-team-nip-oa OWNER.env AGENT.pub OUTPUT-auth.env`. Run it where the owner key already lives; the command reads `BUZZ_PRIVATE_KEY` from `OWNER.env`, not from a command-line argument. Copy only the resulting `BUZZ_AUTH_TAG=...` environment file to the agent host through your secret-installation process. It grants owner-delegated relay access to that agent; protect it as a mode-0600 credential and do not commit it or put it in the Nix store. Set `services.agent-team.harness.authTagFile = name: "/var/lib/agent-team/secrets/${name}-auth.env";` and leave `ownerPrivateKeyFile` null. The root preparer reads this file and exposes only the agent-bound tag through its runtime environment. There is currently no remote minting service or credential-manager integration. Add the agent public key to each intended private channel using the owner identity.
- **Directly admitted identities, such as the current Hermes example, do not use NIP-OA.** Place the corresponding **public** key on the relay host and run `sudo agent-team-admin add-member --pubkey '<64-hex-public-key>' --role member`. Do not combine this with delegation: direct relay membership takes precedence in Buzz 0.3.0 and leaves `agent_owner_pubkey` unset. Configure Hermes only after its directly admitted key file exists, and enable `services.agent-team.hermes.enable` explicitly on that host.

The relay-host `identities` option is for relay-local agents; it does not provision remote agents. The ACP harness root preparer bootstraps the delegated profile before ACP connects, which lets the relay record the owner mapping required for kind-44200 turn metrics.

## Known acceptance boundary

The disposable VM uses a deterministic HTTP fixture, not a real language model. It implements both ordinary chat-completions JSON and streamed SSE responses, including indexed tool calls and optional terminal usage; unit tests cover those protocol shapes. Hermes streams through LiteLLM, so a non-streamed JSON response to `stream=true` is insufficient and can become an empty reply. Fixture request diagnostics record only stream mode, message roles and content types—not prompts, keys or message contents.

In Probe's separate real-model relay reproduction, the model emitted a nonexistent tool syntax and failed to post its channel reply. That real-model tool-syntax behavior is **not investigated or fixed** by the deterministic fixture's write/send sequence; real-model acceptance remains future work.

## Harness substitution

`BUZZ_ACP_AGENT_COMMAND` is exposed as `services.agent-team.harness.agents.<name>.command`, and `args` passes comma-separated ACP arguments. The default `buzz-agent` has no ACP arguments. Other harnesses need their own pinned package, runtime credentials and a real start/mention test. `nixpkgs` may provide Goose; no Codex/Claude adapter is bundled or claimed tested here.

## Useful checks

```sh
systemctl status agent-team-identities litellm hermes-agent
journalctl -u agent-team-harness-assistant -b
curl -fsS http://127.0.0.1:3001/_readiness
curl -fsS http://127.0.0.1:4400/health/liveliness
```

Liveness is not proof of a model request or a complete agent turn. Use the demo's real channel/tool assertions as the baseline. Do not log env files, full command lines containing credentials or production message contents.
