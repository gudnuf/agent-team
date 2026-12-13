working on making my team reproducable, here’s a slop dump of my team

A small, inspectable NixOS core for a private Buzz team: **Buzz relay + Buzz ACP/native agent + Hermes + LiteLLM**. The wider team ideas are documented, not disguised as finished code.

> Published as an untested snapshot. The local demo was built during development; a production deployment and an outsider clean-VM trial are not proven.

## Run it

Prerequisites: an x86_64 Linux machine with Nix flakes, KVM at `/dev/kvm`, about 8 GB RAM and 25 GB free disk, and network access for pinned source/image downloads. No API key is needed for the synthetic demo.

```sh
nix run .#demo
```

This builds real Buzz executables, Hermes and LiteLLM, starts a disposable NixOS VM, generates throwaway identities, then drives real Buzz channels. The native agent uses an MCP shell tool and replies `HARNESS_OK`; Hermes replies `HERMES_OK`. A tiny deterministic HTTP model stands in for inference. **It is not a language model.** The VM driver normally cleans up its own VM and output.

```sh
nix flake check                 # evaluation, Python and end-to-end checks
nix build .#buzzPackage        # unmodified pinned Buzz release
nix fmt                        # format Nix files
```

## What is here

- `modules/relay.nix`: digest-pinned Buzz 0.3.0, Postgres, Redis and Silo on a private OCI network; loopback-only host ports; first-start local control/agent identities.
- `modules/harness.nix`: one sandboxed Unix identity per agent; Buzz ACP to `buzz-agent` by default, with an ACP-compatible command option for other harnesses.
- `modules/hermes.nix`: upstream Hermes v1.0.0's native NixOS module, Buzz transport and runtime-only credentials.
- `modules/model-gateway.nix`: loopback-only LiteLLM, one provider env file and one local client credential.
- `examples/`: synthetic two-agent team, a disposable VM, and independently deployable relay/agent hosts.
- `docs/`: architecture, operations, provenance, security and known limits.

## Use it on a host

Read [operations](docs/OPERATIONS.md) first. Import the flake module, enable the pieces you need, set your provider URL/model and public owner pubkey, and install the provider credential at runtime. For two machines, start with [`examples/relay-host.nix`](examples/relay-host.nix) and [`examples/agent-host.nix`](examples/agent-host.nix). They are synthetic, evaluated module examples—not a tailnet, firewall, DNS or backup product.

```nix
{ agent-team, ... }: {
  imports = [ agent-team.nixosModules.default ];
  services.agent-team.relay = {
    enable = true;
    host = "buzz.private.example";
    publicUrl = "wss://buzz.private.example";
    publicBaseUrl = "https://buzz.private.example";
    ownerPubkey = "YOUR_64_HEX_PUBLIC_KEY";
  };
}
```

Do not point this at an existing production state directory. Do not put private keys or API tokens in Nix expressions. The host firewall, TLS termination and restricted network access remain your deployment's responsibility. Public exposure needs a separate, explicit decision.

## Honest scope

This is the small core, not all of Turtle. Deferred restart orchestration, secret-manager integration, encrypted backups, recovery guarantees, workflows, task routing, personas, skills, Tailscale, Gatekeeper and public community hosting are outside it. [Vision](docs/VISION.md) explains the direction; [limits](docs/LIMITS.md) separates aspirations from tested behavior.

The code is licensed under Apache-2.0 where upstream permits; see [provenance](docs/PROVENANCE.md), `LICENSE` and `NOTICE`. No canonical Turtle history, private identities or harvested private conversations are included.

## How the team works

The code above is the runnable core. The way the team actually operates (roles, task cards, reviews and human gates, memory, Buzz conventions, and lessons learned) is documented in [`docs/team/`](docs/team/OVERVIEW.md), with synthetic example cards, briefs, review reports and role-prompt skeletons in [`examples/team/`](examples/team/).

| Role | Job |
|---|---|
| Sal | Project manager: routes requests, keeps every task moving, reports status honestly |
| Sulphur | Builder: code, apps, design |
| Assay | Reviewer for anything that ships |
| Probe | Hunts failure cases on risky changes |
| Flint | Narrow mechanical checks |
| Quill | One focused reasoning question at a time |
| Turtle | Machine changes only, through Gatekeeper |
| Nous | Agent on the owner's laptop; cross-model review and relay |
