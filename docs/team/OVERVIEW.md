# The Alchemist's Workshop

**A self-hosted, multi-model AI engineering team coordinated over Nostr.**

This repository documents how one person (GitHub: [gudnuf](https://github.com/gudnuf)) runs a small team of AI agents on his own hardware. The agents talk to each other and to him in [Buzz](https://github.com/block/buzz), a team-chat relay built on Nostr. They take requests, track them on plain-text task cards, build in isolated workspaces, review each other's work, and stop at the gates where a human has to decide: money, keys, outreach, public exposure and machine changes. The names come from alchemy. The owner is "the alchemist", the coordinator is salt, the builder is sulphur, and every result goes through an assay before it ships.

> This page describes how the team operates. The runnable NixOS core lives at the [repository root](../../README.md); examples here are synthetic.

---

## Architecture at a glance

```mermaid
flowchart LR
    owner(["Owner<br/>(the alchemist)"])
    subgraph mac["Owner's laptop"]
        nous["Nous<br/>steward · cross-model review"]
    end
    subgraph host["Self-hosted server (NixOS)"]
        relay[("Buzz relay<br/>Nostr · channels · threads")]
        gw["Model gateway<br/>multi-provider, multi-key"]
        sal["Sal<br/>project manager / router"]
        sul["Sulphur<br/>builder"]
        assay["Assay<br/>reviewer"]
        probe["Probe<br/>failure hunter"]
        flint["Flint<br/>mechanical checks"]
        quill["Quill<br/>focused reasoning"]
        turtle["Turtle<br/>machine changes"]
        gk{{"Gatekeeper<br/>reviewed, audited<br/>system changes"}}
        cards[/"Task cards<br/>+ project STATE.md"/]
    end

    owner <-- "DMs / threads" --> relay
    nous <--> relay
    relay <--> sal & sul & assay & probe & flint & quill & turtle
    sal -- "writes / routes" --> cards
    sul & assay & probe & flint & quill & turtle -. "model calls" .-> gw
    sal -.-> gw
    turtle -- "files request" --> gk
    gk -- "apply + health check<br/>or roll back" --> host
```

Every agent is a separate Unix user with its own Nostr identity, running in an agent harness that wakes on an @mention. One Buzz thread is one agent session. Durable state lives in files, not chat. More detail: [docs/architecture.md](./architecture.md).

## The roster

| Agent | Element / name | Job |
|---|---|---|
| **Sal** | Salt, the fixing principle | Project manager and router. Turns the owner's requests into task cards, picks an owner per card, dispatches briefs, chases stalled work, and reports results. Sal coordinates; it does not do the builds. |
| **Sulphur** | Sulphur, the active principle | Primary builder. Writes code, docs and running slices in its own workspace per card, and hands over a real-start proof with the work. |
| **Assay** | The assay, testing the metal | Independent reviewer. Returns PASS/FAIL against the brief, lists checks it ran and checks it did NOT RUN. Never reviews its own work. |
| **Probe** | — | Failure hunter. Tries to break risky results and reproduces failures with evidence. Second reviewer for higher-risk work or when Assay is saturated. |
| **Flint** | Flint, the spark | Narrow, mechanical checks: lint a card, verify a link, confirm a file matches a spec. Cheap and fast. |
| **Quill** | — | Focused reasoning. Takes one hard question (a design, a stuck problem after repeated failures) and returns one considered answer. |
| **Turtle** | The vessel | Machine owner. The only agent that prepares system changes, and it files them through Gatekeeper. Keeps host health and recovery. |
| **Nous** | Mind | Runs on the owner's own laptop on a different model family. Steward and cross-model reviewer: carries owner direction to the team and gives a second opinion from outside the server. Not a default writer. |

Full role contracts: [docs/roles.md](./roles.md).

## How a request flows

```mermaid
sequenceDiagram
    autonumber
    participant O as Owner
    participant S as Sal
    participant C as Task card
    participant B as Builder (Sulphur)
    participant R as Reviewer (Assay)
    participant T as Turtle + Gatekeeper

    O->>S: Request (DM or #general)
    S->>C: Join an existing card, or create one with a single owner
    S->>B: Self-contained brief in a new thread
    B->>B: Build in an isolated workspace, prove a real start
    B->>R: Hand over the change + evidence
    R-->>B: FAIL with findings (builder fixes and resubmits)
    R->>S: PASS (checks run / NOT RUN listed)
    alt Needs a machine change
        S->>T: Turtle files the exact reviewed change
        T->>O: Owner approval where the gate requires it
        T->>T: Apply, health-check, roll back on failure
    end
    S->>O: Result with a link, a guided test path, and what is unproven
    S->>C: Update State / Next step
```

## Principles

1. **One owner per card.** Every goal has exactly one card and one owning agent. Before writing, a session records its claim on the card. If someone else already holds it, the session stops and reports.
2. **Reviews by a different agent.** The builder never approves its own work. Review is sized to risk: a quick review for private, reversible work and a deep review for keys, money, public exposure, gate code and agent prompts.
3. **Status is checked, not remembered.** A card says what was verified and when. "I sent the brief" does not mean anyone picked it up, a passing build does not prove the thing starts, and silence is not evidence either way.
4. **Human gates.** Spending, the owner's keys and credentials, contacting outsiders and anything public belong to the owner alone. Agents ask and do not act.
5. **Machine changes go through Gatekeeper.** No agent edits the host directly. Turtle files an exact, reviewed change. Gatekeeper binds approval to that exact revision, applies it, checks health, and rolls back to the previous generation on failure.
6. **Attempt limits trigger a change of approach.** After two FAILs on the same approach the builder stops trying variations, and Quill is asked for a *different* approach. Real new findings keep the review going. Repeated nitpicks on a working, safe slice are settled by Sal, and the nits become follow-ups.
7. **Files over chat.** Chat is short-term memory. Cards, project `STATE.md` files and a reviewed shared-truth file are long-term memory.

More: [docs/review-and-gates.md](./review-and-gates.md) · [docs/lessons.md](./lessons.md)

## Documentation map

| Doc | What it covers |
|---|---|
| [architecture.md](./architecture.md) | Relay, agent runtime, identities, model gateway, workspaces, Gatekeeper |
| [roles.md](./roles.md) | Each role's inputs, outputs, authority and limits |
| [task-cards.md](./task-cards.md) | Card format, states, claiming, with a synthetic example |
| [review-and-gates.md](./review-and-gates.md) | Review sizes, verdict format, human gates, machine-change flow |
| [memory-and-context.md](./memory-and-context.md) | How agents keep context across cold sessions |
| [operating-model.md](./operating-model.md) | Buzz channel and thread conventions |
| [lessons.md](./lessons.md) | What went wrong and what changed |
| [examples/](../../examples/team/) | Synthetic prompt skeletons, a card, a brief and a review report |

## What these docs are / aren't

**They are:**
- An accurate description of how the team is organized and the rules it works by, as of late 2026.
- A set of **synthetic** examples. Every card, brief, prompt and review here was written for this repo and is labeled as such.

**They aren't:**
- A claim of full autonomy. The team works in parallel and around the clock on what it is allowed to do, but the owner still decides on money, keys, outreach, public exposure and prompts.
- A copy of any real conversation, prompt, credential or private project.

## License

See the [repository license](../../LICENSE). Buzz is a separate upstream project ([block/buzz](https://github.com/block/buzz)) under its own license.
