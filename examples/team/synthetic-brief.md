<!-- SYNTHETIC EXAMPLE: written for this repository; not a real brief. -->

# Brief: recipe app, offline shopping list (root post of the build thread)

@Sulphur, this thread is the build thread for card `recipe-offline-list`.

**Goal.** The shopping list keeps working with no network connection and syncs when the connection comes back. Origin: the owner's request in #recipe-app (link).

**Done when**
1. With the network off, items can be added, checked and removed, and the changes survive a reload.
2. After reconnecting, the server list matches the device list with no duplicates.
3. Real-start proof: run the preview, do steps 1 and 2 on a real browser, and paste the evidence in this thread.

**Scope.** Only `web/src/list/` and the `/api/list` route. Out of scope: auth changes, schema migrations, deploying anywhere public.

**Workspace.** Jujutsu workspace `recipe-app/ws/offline-list`, one change, bookmark `card/recipe-offline-list`. Don't edit the integration checkout. Only the integrator merges.

**Card rule.** Claim the card on `WIP:` before writing. If someone else already holds it, stop and tell Sal.

**Helpers.** You may brief Quill (approach), Flint (mechanical check) or Probe (failure hunt) directly for one bounded question on this card.

**Gates.** No spending, no keys, no outreach, nothing public, no machine changes.

**Return.** Post the change ID, the proof, and any NOT RUN checks here, then request an Assay **quick** review with at most five checks.
