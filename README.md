working on making my team reproducable, here’s a slop dump of my team

<p align="center"><img src="docs/assets/hero.svg" alt="Diagram of the fulfilled agent-team vision. The owner and teammates talk directly and each has a shadow agent; intent flows onto a Buzz relay where agents talk with fidelity and provenance. Sal routes task cards to Sulphur (builder), Assay (review of the exact SHA) and Turtle (machine changes), with Quill, Probe and Flint on call. Gatekeeper applies only the approved SHA to a NixOS fleet, with a health check or rollback. A model gateway serves every agent, and a shared mind feeds verified results and lessons back into the loop." width="100%"></p>

<p align="center"><em>Where this is going. The repository below is the small, runnable core of it.</em></p>

A small, inspectable NixOS core for a private AI agent team on [Buzz](https://github.com/block/buzz): a Buzz relay, a Buzz ACP/native agent, Hermes, and a LiteLLM model gateway. Humans set intent, agents talk over signed Nostr events, and provider keys stay behind the gateway. The wider team practice (roles, task cards, reviews, human gates and memory) is written up in [`docs/team/`](docs/team/OVERVIEW.md), and the direction is in [VISION](docs/VISION.md).

> Reviewed snapshot: the disposable-VM demo passed from a clean checkout, with both replies and the agent's owner-linked turn metric accepted by a real relay. It ran against a deterministic stand-in, not a language model. A real model or provider, a production or multi-machine deployment, an outsider clean-machine trial, and full license and image-provenance checks are not proven.

---

## Setup: instructions for your coding agent

> **Human:** point your coding agent at this README. **Agent:** everything below is addressed to you.

### Ground rules

- **Stop and ask the human before:** exposing anything publicly (ingress, DNS, open ports, publishing); handling any private key or provider credential; making provider requests, which can cost money; applying configuration to a real host; or pointing this at an existing production state directory.
- Never put private keys or API tokens in Nix expressions, the repository or commit messages. Nix configuration holds **paths**, never secret values.
- Report what you ran and what it printed, and list the checks you did **not** run.

### 1. Check prerequisites

Verify each one, and stop with a clear report if any is missing:

- an x86_64 Linux machine (`uname -m` prints `x86_64`);
- Nix with `nix-command` and `flakes` enabled;
- KVM at `/dev/kvm`;
- about 8 GB RAM and 25 GB free disk;
- network access for pinned source/image downloads.

No API key is needed for the synthetic demo.

### 2. Run the demo

```sh
nix run .#demo
```

This builds real Buzz executables, Hermes and LiteLLM, starts a disposable NixOS VM, generates throwaway identities, then drives real Buzz channels. **Success:** the native agent uses an MCP shell tool and replies `HARNESS_OK`, Hermes replies `HERMES_OK`, and the run ends with:

```text
PASS: HARNESS_OK and HERMES_OK; real relay stored an authorized kind-44200 metric and both synthetic replies
```

A tiny deterministic HTTP model stands in for inference. **It is not a language model**, so a pass proves wiring, not inference quality. The VM driver normally cleans up its own VM and output; `AGENT_TEAM_DEMO_OUTPUT` selects a different output directory. Never reuse the demo's generated identities for a real team.

### 3. Run the checks

```sh
nix flake check                 # evaluation, Python and end-to-end checks
nix build .#buzzPackage        # unmodified pinned Buzz release
nix fmt                        # format Nix files
```

`nix flake check` also runs the demo test, so it needs the same KVM and network resources.

### 4. Adapt it to the human's site

Read [operations](docs/OPERATIONS.md) first, then pick a starting shape:

- **One host:** use [`examples/local.nix`](examples/local.nix) as the shape, not as a ready-made host. Never import `examples/demo-vm.nix` outside the test.
- **Two machines:** start from [`examples/relay-host.nix`](examples/relay-host.nix) and [`examples/agent-host.nix`](examples/agent-host.nix), and follow [Two machines](docs/OPERATIONS.md#two-machines) for agent keys, owner attestations (NIP-OA) and relay membership.

Ask the human for these. Do not guess or invent them:

- the relay's stable `host`, plus the `publicUrl` and `publicBaseUrl` it will be reached at over their private network;
- the owner's **public** key (64 hex). Never ask for the private key;
- the model and the OpenAI-compatible provider base URL;
- the provider credential. The human installs it at runtime as `/var/lib/agent-team/secrets/provider.env` (owned by root, mode 0600, containing `PROVIDER_API_KEY=...`). It never goes in the repository or the Nix store;
- their private TLS/WebSocket ingress, firewall and backup choices. These remain their deployment's responsibility.

Then import the flake module and enable the pieces they need:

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

The examples are synthetic. The two-machine files are illustrative module fragments, not evaluated complete hosts, and none of them is a tailnet, firewall, DNS or backup product. **Stop and ask** before applying. Changes go through the human's normal host-review/deployment process; this repository does not activate a host. Afterwards, use the [useful checks](docs/OPERATIONS.md#useful-checks). Liveness is not proof of a complete agent turn, so finish with a real mention in a private test channel.

### Where things are

- `modules/relay.nix`: digest-pinned Buzz 0.3.0, Postgres, Redis and Silo on a private OCI network; loopback-only host ports; first-start local control/agent identities.
- `modules/harness.nix`: one sandboxed Unix identity per agent; Buzz ACP to `buzz-agent` by default, with an ACP-compatible command option for other harnesses.
- `modules/hermes.nix`: upstream Hermes v1.0.0's native NixOS module, Buzz transport and runtime-only credentials.
- `modules/model-gateway.nix`: loopback-only LiteLLM, one provider env file and one local client credential.
- `packages/`: the unmodified pinned Buzz release, and `agent-team-nip-oa`, the small tool that mints an agent's owner attestation.
- `tests/`: the disposable-VM demo, the deterministic stand-in model and its unit tests.
- `examples/`: synthetic two-agent team, a disposable VM, and relay-host and agent-host fragments for two machines.
- `docs/`: [architecture](docs/ARCHITECTURE.md), [operations](docs/OPERATIONS.md), [security](docs/SECURITY.md), [limits](docs/LIMITS.md) and [provenance](docs/PROVENANCE.md); team practice in [`docs/team/`](docs/team/OVERVIEW.md) with synthetic examples in [`examples/team/`](examples/team/).

### Out of scope: don't claim or build these

This is the small core, not all of Turtle. Deferred restart orchestration, secret-manager integration, encrypted backups, recovery guarantees, workflows, task routing, personas, skills, Tailscale, Gatekeeper and public community hosting are outside it. [Limits](docs/LIMITS.md) separates aspirations from tested behavior. No canonical Turtle history, private identities or harvested private conversations are included.

The code is licensed under Apache-2.0 where upstream permits; see [provenance](docs/PROVENANCE.md), `LICENSE` and `NOTICE`.
