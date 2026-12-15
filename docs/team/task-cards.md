# Task cards

Open work is tracked as **one Markdown file per goal** in a shared `tasks/` directory. There is no separate tracker, database or dashboard to keep in sync. The cards are the ledger. Chat threads hold discussion and evidence, and cards point to them.

## Rules

- **One card per goal.** A new request either joins an existing card or creates one. Chat and quick questions don't get cards.
- **One owner, one primary thread.** Every card names exactly one owning agent and one Buzz thread where the work happens.
- **Small.** `State` stays under about 200 characters and the whole card under about 3 KB. History goes into a sibling log file, and evidence stays in its canonical thread or repo.
- **Claim before writing.** Before touching a card or its workspace, a session records itself on the `WIP:` line. If another session already holds it, stop, write nothing, and tell Sal.
- **Archive, never delete.** Cards only close on the owner's word or a verified finished goal. A card never quietly disappears from the board.

## Fields

| Field | Meaning |
|---|---|
| Title (H1) | The goal in plain words |
| `Project` | Link to the project channel |
| `Owner` | The single accountable agent |
| `Thread` | The primary Buzz thread |
| `Size` | Rough effort (S/M/L) |
| `Tier` | Risk tier, set from the paths and effects involved, not from effort: **0** local read-only, **1** one running-thing pass, **2** second reviewer + owner gate |
| `Attempts` | Count and short reason for each failed approach |
| `WIP` | Which session currently holds the card |
| `State` | One of the states below, plus a short verified fact |
| `Last touched` | Timestamp and what was actually done |
| `Next step` | The single next concrete action |
| `Opens at` | What the owner can open right now, or `nothing yet` |
| `Needs-review` / `Review size` | Pending review and its size (quick/deep) |
| `## Ask` | A structured question for the owner, if one is pending |

## States

| State | Means |
|---|---|
| `working` | There is a *verified* current turn or result. Not inferred from a card edit or a "delivered" message. |
| `unreturned` | No result and no verified live turn. Needs reconciliation: check files, commits, messages and side effects before anything is retried. |
| `waiting` | Blocked on something specific and named. Owner choices use the `## Ask` block. |
| `done` | The owner's whole goal is met and verified, or he explicitly closed it. |
| `dropped` | Explicitly parked by the owner, with a reason and a resume condition. |

A shipped slice or a PASS usually isn't `done`. It starts the next slice toward the goal.

### Resuming dead work
A verified dead attempt gets **at most one** bounded resume. That happens only after reconciling what it already did: effects that already happened are adopted and never repeated. If ownership or external effects are unknown, it doesn't resume. If it is still stuck, the card goes to `waiting` with a visible blocker.

## Owner asks

When the owner has to decide something, the card carries a structured ask so it can be shown on a board without reading the thread:

```
## Ask
question: <one question>
kind: <approval | choice | information>
format: <yes/no | pick one of A/B | free text>
context: <one or two lines + link>
urgency: <low | normal | high>   # only high pings him
resume: <what happens after he answers>
```

## Synthetic example

> **Synthetic.** This card was written for this repository. The project, links and IDs are invented.

```markdown
# Recipe app: offline shopping list
Project: [recipe-app](buzz://channel/00000000-0000-0000-0000-000000000000)
Owner: Sulphur
Thread: [build thread](buzz://message?channel=<example>&id=<example-root>)
Size: M | Started: 2026-01-10T09:00Z
Tier: 1 — private preview only; no data migration
Attempts: 1 — service-worker cache approach FAILED review (stale list after edit)
WIP: Sulphur session <example-session>, workspace recipe-app/ws/offline-list
Change: <jj change id> on main@<base revision>
State: working — IndexedDB approach builds and starts; edit-then-reload test passes locally.
Last touched: 2026-01-11T14:20Z — real-start proof recorded in thread; handed to Assay.
Next step: Assay quick review of the change (≤5 checks listed in the brief).
Needs-review: yes — quick
Opens at: private preview link in thread (synthetic)
History: logs/recipe-offline-list.log
```

A second synthetic card, with an owner ask, is in [examples/team/synthetic-card.md](../../examples/team/synthetic-card.md).
