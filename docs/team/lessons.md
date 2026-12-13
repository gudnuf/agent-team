# Lessons learned

These are honest notes from running the team. Most of the rules in the other documents exist because one of these went wrong first.

## A delivered brief is not a running turn
**What happened:** briefs were sent, the relay confirmed delivery, and the card was marked as in progress. Some of those turns never started, or died partway, and nobody noticed for hours.
**What changed:** card states separate *delivered*, *picked up*, *running* and *returned*. `working` requires a verified live turn or a result. A dispatch with no pickup after ~30 minutes gets a liveness check and a re-send. Silence is treated as **unknown**, never as alive or dead.

## Completion is not a report
**What happened:** an agent session ended cleanly ("end of turn") but produced no report.
**What changed:** a result is the report plus its evidence, not the process exit. Reviewers look for the artifact, not the status code.

## A build passing is not a start passing
**What happened:** changes that compiled and passed unit tests failed on first real start because of paths, permissions or environment.
**What changed:** builders hand over a real-start proof using the simplest real test, and reviewers check it.

## Cap attempts, then change approach
**What happened:** a builder kept making small variations on a failing approach, and each attempt cost a review round.
**What changed:** after two FAILs, the builder asks Quill for a *different* approach. For one machine change that failed at a different fixture stage on each of several VM boots, the next boot was held until the approach had been reviewed.

## Review loops need a tie-breaker, not a cap
**What happened:** reviews of working slices kept turning up new minor points, so nothing shipped.
**What changed:** real defects continue without a cap. Repeated nits on a working, safe slice go to Sal, who ships the slice and files the nits as follow-ups. Safety-related findings are never nits.

## Size the review to the risk
**What happened:** quick documentation changes were getting adversarial, multi-hour reviews, and briefs for reviews were longer than briefs for builds.
**What changed:** there are two review sizes, quick and deep, with time limits. A brief names at most five checks. Unfinished checks are listed as NOT RUN and the verdict is given on what was checked.

## One writer per card
**What happened:** two sessions edited the same card at once, and one overwrote the other's update.
**What changed:** claim the card on `WIP:` before writing. If someone else already holds it, stop and report.

## Never clean someone else's files
**What happened:** recovering from a dead turn risked throwing away another session's uncommitted work.
**What changed:** per-card Jujutsu workspaces, a firm ban on reset, clean or history rewrite of another owner's files, and stopping processes only by the PID recorded at launch.

## Measure before tuning
**What happened:** usage looked lopsided across model-provider keys, and the obvious fix was to raise limits.
**What changed:** the team read the gateway's routing algorithm first. It was in-flight least-busy routing, which naturally favors the first key when calls are sequential. The response was to measure and add useful concurrent work, not to change limits blindly. Configured capacity is not measured headroom.

## A rulebook isn't memory
**What happened:** a well-typed shared-facts file existed, but cold sessions didn't read it or update it consistently.
**What changed:** core memory holds *pointers* to where to look, updates to shared truth go through a bounded propose-then-verify path, and unknowns are recorded as unknowns.

## Don't claim what isn't running
**What happened:** documents described planned automation, such as periodic sweeps, in a way that read as if it were active.
**What changed:** documents mark proposed mechanisms explicitly as not active until the exact implementation passes review, the gate, and approval. This repo follows the same rule.
