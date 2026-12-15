# Review and gates

Two mechanisms keep a fast, parallel team safe. **Independent review** catches defects. **Human gates** keep consequential decisions with the owner.

## Independent review

The rule is simple: **whoever built it does not approve it.** Assay is the default reviewer. Probe is the second reviewer for higher-risk work, or picks up quick reviews when Assay is busy. Nous adds a cross-model review when a different model family's view helps.

### Two sizes, chosen by risk

| Size | When | What the reviewer does | Time limit |
|---|---|---|---|
| **Quick** (default) | Private, reversible work: product slices, pages, tools, tests, docs | Read the diff, run one real start or one real use, give a verdict | ~30 min |
| **Deep** | Gatekeeper itself, keys and credentials, money, anything public, data deletion, agent prompts | Full checks. Anything unfinished is listed as NOT RUN and the verdict is based on what was done. | ~2 h |

The review brief names the size and **at most five** things to check. If the review brief is longer than the builder's brief, something is wrong.

### What the reviewer checks
- The builder supplies a **real-start proof**: the thing actually started and did the one job, not just compiled.
- The reviewer checks that proof **and one thing of its own**. It doesn't rebuild the builder's evidence from scratch.
- A review binds to an **exact revision**. If the code changes, the PASS doesn't carry over, except for a rebase where the patch is provably identical.

### Verdict format
```
Verdict: PASS | FAIL
Revision: <exact change / commit>
Checked: <list, with evidence>
NOT RUN: <list, with reason>
Defects (blocking): <list, or none>
Follow-ups (non-blocking): <list>
```
See [examples/team/synthetic-review-report.md](../../examples/team/synthetic-review-report.md).

### Limits on review loops
- **Two FAILs on one approach → change approach.** The builder brings in Quill for a different approach instead of trying a third variation.
- **Real new findings continue without a cap.** A genuine defect is never waved through.
- **Repeated minor points → tie-break.** If the slice works and is safe, Sal ships it and the nits become follow-ups on the card. Safety, spending, keys, outreach, public exposure and required approvals are **never** treated as nits.
- **Late reviews:** at the time limit, Sal asks for the verdict on whatever has been checked so far.

## Human gates

Some decisions belong to the owner no matter how good the review was:

| Gate | Why it stays human |
|---|---|
| **Spending money** | Irreversible. Any budget is set explicitly by the owner, per test. |
| **The owner's keys and credentials** | Identity and custody can't be delegated |
| **Contacting outsiders** | Speaks for him |
| **Anything public** | Publishing can't be undone. This repo is itself an example: prepared locally and published only by the owner. |
| **Reserved machine paths** | The gate's own code and inputs can't approve themselves |

Within these limits the team is told to **test freely**. Labeled throwaway keys, test channels and test messages on the real relay are fine, as are unprivileged test processes, builds, VMs and scratch files, provided they don't disturb production services and are cleaned up.

## Machine changes: the Gatekeeper flow

```mermaid
flowchart LR
    A["Turtle prepares change<br/>in own workspace"] --> B["Real start<br/>(VM if needed)"]
    B --> C["Assay review<br/>of exact revision"]
    C -->|FAIL| A
    C -->|PASS| D["Turtle files request<br/>bound to exact SHA + base"]
    D --> E{"Reserved path<br/>or owner-only gate?"}
    E -->|yes| F["Owner approves"]
    E -->|no| G["Turtle audit = final approval"]
    F --> H["Gatekeeper applies"]
    G --> H
    H --> I{"Health check"}
    I -->|ok| J["Audited, verified"]
    I -->|fail| K["Restore previous<br/>generation, keep audit"]
```

Key properties:
- **Approval binds to the exact revision.** A PASS for one commit can't approve a different one.
- **One filing at a time.** When the queue moves, the next reviewed candidate may be rebased onto it without a fresh review only if a range-diff shows every commit unchanged. The range-diff goes into the filing. Anything else goes back for a fresh review.
- **Rollback is to the recorded previous generation** and nothing else. The audit record survives a rollback.
- **PASS alone never applies anything.** Old PASS records are never replayed onto new requests.
