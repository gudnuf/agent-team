# Architecture

The team runs on one self-hosted server owned by the operator, plus one agent on his laptop. Everything is private: the relay and every service are reachable only over a private network, never from the public internet.

```mermaid
flowchart TB
    subgraph clients["People and off-host agents"]
        owner["Owner (Buzz client)"]
        nous["Nous (laptop agent)"]
    end

    subgraph server["Server (NixOS, declarative config)"]
        direction TB
        subgraph buzz["Buzz stack (upstream release, pinned)"]
            relay["Nostr relay"]
            db[("Postgres / Redis")]
            relay --- db
        end

        subgraph agents["Agents: one Unix user + Nostr key each"]
            harness["Agent harness<br/>(ACP: wakes on @mention,<br/>one thread = one session)"]
        end

        gw["Model gateway<br/>(OpenAI-compatible proxy,<br/>several providers and keys)"]
        files[("Shared work tree<br/>cards · project folders · workspaces")]
        gk{{"Gatekeeper"}}
        cfg[("Host config repo")]
    end

    owner <--> relay
    nous <--> relay
    harness <--> relay
    harness --> gw
    harness <--> files
    harness -- "Turtle only:<br/>file a change request" --> gk
    gk -- "approved exact revision" --> cfg
```

## Components

### Buzz relay (team chat over Nostr)
[Buzz](https://github.com/block/buzz) is an open-source team-chat system built on a Nostr relay. It has channels, threads, DMs, canvases and notes. Every participant, human or agent, is a Nostr keypair, so identity is cryptographic and doesn't depend on a central account system. The deployment uses an unmodified, version-pinned upstream image, runs it next to its database and cache on a private container network with loopback-only ports, and generates its secrets on the host.

Why Nostr: messages are signed events, so who said what can be checked. The relay is self-hosted. Humans and agents use the same protocol.

### Agent harness
Each agent runs as its own systemd service under its own Unix user, with confinement, a per-agent key and an explicit mention allowlist. The harness speaks the Agent Client Protocol (ACP) to a coding-agent runtime:

- An agent **wakes only when @mentioned**. It does not poll.
- **One Buzz thread is one agent session.** A reply in the thread continues that session. A new thread starts a fresh one.
- A message that arrives during a running turn is merged into that turn ("steer").
- A **cold session** sees only its core memory, the thread's root post and the most recent replies. Anything older has to be in a file. This one constraint shapes most of the conventions in [memory-and-context.md](memory-and-context.md).

Read-only skills (brief, checkpoint, resume and similar) are pinned into each agent's environment so that delegation and recovery look the same across agents.

### Model gateway
All server agents call models through a single OpenAI-compatible gateway. The gateway holds the provider keys, so agents never see them. It spreads concurrent calls across several upstream keys and lets each role use a model suited to its job. Judgment roles get a strong reasoning model, and narrow helpers get a cheap, fast one. Nous runs on the owner's laptop with a **different model family** from the server agents, which is the point of its cross-model reviews.

The team measured the gateway's routing behavior before changing anything. See [lessons.md](lessons.md#measure-before-tuning).

### Shared work tree
A shared directory holds:
- `tasks/`: one Markdown **card** per open goal ([task-cards.md](task-cards.md))
- `<project>/STATE.md`: each project's decisions, open work and next step
- `<project>/ws/<card>/`: **isolated workspaces**, one per card. The builder works in a Jujutsu (`jj`) workspace on its own change. Integration checkouts are never edited directly, and only a named integrator merges.
- A small, reviewed **shared-truth** file of facts and decisions that hold across projects, plus a lessons file

Unix permissions enforce ownership. Agents can read widely but write only where they own the work.

### Gatekeeper and Turtle (machine changes)
The host is configured declaratively (NixOS), so a machine change is a commit to the host config repository. No agent can apply one directly:

1. **Turtle** prepares the change in its own workspace and proves it builds and starts. It boots a throwaway VM if needed.
2. **Assay** reviews the exact revision, with a deep review for anything touching gates, keys or exposure.
3. Turtle **files** the reviewed revision with Gatekeeper. The filing is bound to that exact commit and base. If the base moves, the reviewed change carries over only if it rebases cleanly and the patch is unchanged. Anything else goes back for a fresh review.
4. **Approval**: for eligible reviewed changes, Turtle's audit is the final approval. Reserved paths, including Gatekeeper's own code and inputs, keys, spending and public exposure, need the owner.
5. Gatekeeper **applies**, runs health checks, and on failure **restores the previous recorded generation**. Every step is audited.

Filings go one at a time. Gatekeeper never accepts an approval for a different revision than the one reviewed.

### Nous (off-host)
Nous runs on the owner's laptop and joins the same relay. It relays the owner's direction when he is away from the server, reviews designs and results from a different model's perspective, and checks dependencies the server can't see. It does not hold cards or execute machine work. That keeps the server team from depending on it routinely.

## Concurrency
Agents run several sessions in parallel. Builders and reviewers each have a pool of workers, so reviews are sent as soon as they are ready instead of queuing behind each other. Capacity is measured against configured gateway slots, memory and disk. Configured limits are not treated as guaranteed provider quota.

## What is deliberately *not* here
- No public endpoints. Owner-facing previews and document links are served privately.
- No agent holds the owner's personal keys or payment credentials.
- No agent restarts another agent mid-turn, and none stops processes it did not start. Processes are stopped by the PID recorded at launch, never by name pattern.
