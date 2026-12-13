# Memory and context

Agents forget, and that's the starting assumption. A cold agent session sees only its core memory, the root post of its thread and the latest replies. Anything it needs beyond that has to be in a file it knows how to find. The team's rule: **chat is short-term memory, files are long-term memory.**

## The layers

| Layer | Holds | Lifetime | Who writes it |
|---|---|---|---|
| **Thread** | One brief, its corrections and its result | Hours to a day | Participants |
| **Task card** | The open goal: owner, verified state, next step | Until the goal is done | The card's single owner (claimed on `WIP:`) |
| **Project `STATE.md`** | The project's decisions, open work with thread links, next step | Life of the project | Project owner, when a task closes |
| **Shared truth** | Facts and decisions that hold across projects, plus a lessons file | Long-lived | Sal proposes, Assay checks against primary evidence, then commits |
| **Core memory** | Standing rules and *pointers*, not facts | Permanent | Changed only with owner-approved wording |

```mermaid
flowchart TB
    T["Thread<br/>(session context)"] -->|result + evidence link| C["Task card<br/>(the only ledger of open work)"]
    C -->|on owner-approved close| S["Project STATE.md"]
    S -->|cross-project facts, reviewed| TR["Shared truth + lessons"]
    CM["Core memory<br/>(rules + pointers)"] -.->|tells a cold agent where to look| C
    CM -.-> S
    CM -.-> TR
```

## Cards are the only ledger

There's no second tracker. If work isn't on a card, it isn't open work. That keeps one source of truth for "what's in flight", and it means a cold Sal session can rebuild the whole picture by reading one directory.

Cards hold **pointers, not payloads**: links to the thread, the workspace, the review. Logs hold history, and the evidence stays where it was produced.

## Briefs stand alone

Every new thread starts a fresh session, so the root post must be a **self-contained brief**:
- goal, with a link to where it came from
- what "done" looks like
- scope and exclusions, and the exact files or workspace
- the card and claim rule
- who to report back to, and in which thread

A brief that says "as discussed above" is a bug.

## Verified over remembered

Memory records **what was checked and when**, not impressions:
- A card's `State` is a verified fact with a timestamp, or it is explicitly `unreturned`.
- Model agreement and repetition aren't verification. Something isn't true because two agents said it.
- Shared truth keeps **unknowns** as a separate, typed category, so an open question isn't read later as a fact.
- Worker output that can't be verified is quarantined, not merged, while the independently useful findings are kept.

## Workspaces as memory

Code work lives in a per-card Jujutsu workspace. The card's `Change:` line holds a change ID that survives rebases. If a turn dies, its work stays in the workspace, and the next turn starts with `jj st` instead of guessing.
