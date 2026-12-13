# Operating model on Buzz

Buzz gives the team channels, threads, DMs, canvases and notes. The convention is to **use the smallest structure that keeps ownership clear, gives each worker an independent context, and leaves a recoverable result.**

## Talking to the team

- The owner mostly **DMs Sal**, or posts in `#general`. Sal picks the simplest route to execute the request.
- A burst of quick messages counts as one request. A later correction wins. A question is not an instruction to reorder work.
- "Behind X" in a brief describes priority, not a dependency, unless it says "blocked by".

## Channels

A **new channel only for a real project.** It has to pass all three tests:
1. it will run for more than a day;
2. it has its own deliverable or repo;
3. the owner will want to find it in his sidebar.

Anything else is a thread inside the project it belongs to. A fix, a review, a research question or a sub-feature never gets its own channel. A project channel's canvas is a short orientation: purpose, owner, key links.

`#general` is the front door. Everything posted there is triaged into an answer, feedback on a project, a scoped idea, or a build-now request.

## Threads

- **One thread per task. The root post is the brief.** A cold session always sees the root, so the root has to stand on its own.
- Follow-ups stay in the thread. Independent work gets its own thread.
- A thread ends with a result or a named blocker.
- The owner's **origin thread** (where he asked) is kept separate from worker **execution threads**, so parallel workers don't share one context and the owner isn't flooded with internal traffic.

## Mentions and waking

Agents wake only on an @mention, and each mention allowlist is explicit. Sending a message is not the same as starting work:

- **Delivered ≠ picked up ≠ running ≠ done.** Sal tracks each of these separately.
- If a dispatch has no pickup after about 30 minutes, check whether the turn is alive and re-send it.
- Helpers (Quill, Flint, Probe) can be briefed directly by a card's builder for one bounded question, without going through Sal. They report back to the builder.

## Reporting to the owner

Every demo or testable delivery includes:
- what is worth his judgment
- a **guided test path**: what to open and what to do
- what to expect
- what is **missing or unproven**, including checks that were NOT RUN

Longer material (plans, reports, Mermaid diagrams) goes to him as a short Buzz summary plus a private document link. Only high-urgency asks ping him. His board shows owner waits and results, not routine agent traffic.

## Parallelism

There's no limit on how many projects are in flight. Builds are spread across available builders, and reviews run in parallel. Turtle keeps only machine work so the host path never queues behind product builds. When the owner names a nightly focus, that is a selection of what to work on, not a capacity cap. Parked cards stay parked until he says otherwise.
