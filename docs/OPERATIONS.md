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
PASS: real Buzz + LiteLLM + native Buzz harness + Hermes; synthetic channel replies and tool call
```

The driver owns its temporary VM. Do not reuse its generated identities for a real team. `AGENT_TEAM_DEMO_OUTPUT` can select a different output directory. `nix flake check` also runs this test, so it needs the same KVM/network resources.

## Real single-host sketch

Use `examples/local.nix` as the shape, not as a ready-made host. Do **not** import `examples/demo-vm.nix` outside the test. Supply a complete NixOS host configuration and:

1. Import `agent-team.nixosModules.default`.
2. Set the relay's stable `host`, `publicUrl`, `publicBaseUrl` and `ownerPubkey`. Prefer an existing owner key for real use; the generated local control identity is for isolated experiments.
3. Enable relay identities, harness agents and optionally Hermes. Choose a model and provider base URL.
4. Create `/var/lib/agent-team/secrets/provider.env` as root, mode 0600, containing `PROVIDER_API_KEY=...`; never place that file in the repository or Nix store.
5. Configure private TLS/WebSocket forwarding to `127.0.0.1:3000`, firewall policy and storage/backup policy. Relay health is on `127.0.0.1:3001`; LiteLLM defaults to `127.0.0.1:4400`.
6. Apply through your normal host-review/deployment process and inspect units/logs. This repository does not activate your host.

Create a private channel with your owner identity, add the synthetic agent public key, and mention its configured display name. Owner key files and relay state are local runtime artifacts; do not print or copy them into tickets.

## Two machines

See `examples/relay-host.nix` and `examples/agent-host.nix`. Generate each agent private key on the agent host using the pinned `buzz-admin generate-key` without printing it into a shared log. Store `BUZZ_PRIVATE_KEY=...` in the configured root-only key file. Place the corresponding **public** key on the relay host and run:

```sh
sudo agent-team-admin add-member --pubkey '<64-hex-public-key>' --role member
```

Install the owner public key (not its private key) on the agent host. Configure Hermes only after its key file exists. Enable `services.agent-team.hermes.enable` explicitly on that host. The relay-host `identities` option is for relay-local agents; it does not provision remote agents.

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
