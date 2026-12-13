# Vision: speed with comprehension

The direction is a team that moves quickly because people understand the system well enough to trust it. The desired endpoint is a conversation that leads to working prototypes and then real engineering, without humans reviewing every line. That trust must come from an inspectable, well-understood substrate—not from volume of output or an unsupported autonomy claim.

> Understand deeply → establish trust → grant bounded autonomy → go faster → repeat.

The process is the product. This repository is iteration zero: make the substrate itself small, composable and understandable before expanding what it can do. The North Star's long-term team is four people with complementary strengths, each free to contribute across the work rather than confined to rigid specialties.

## The runnable core is not the whole vision

The immediate goal is a team whose **runtime, identities, permissions, tools and operating practices** can be reconstructed without copying a private host. A person should be able to inspect the small core, choose their own models and identities, run it on an isolated network and grow it deliberately.

Four layers keep that goal bounded:

1. **Runnable core (this repository).** Buzz carries signed messages. Buzz ACP connects an ACP-compatible harness, and the native Buzz agent provides a minimal tool-using path. Hermes has its own messaging/runtime path. LiteLLM isolates provider credentials. Small NixOS modules provide users, state and process lifecycle.
2. **Your site configuration.** Hostnames, private ingress, firewall, DNS, the owner's public key, channel membership, provider credentials, secret management, storage and backups are deployment decisions, not generic defaults.
3. **Your team.** Personas, prompts, memory policy, skills, permissions, task cards, reviews and routing belong in separately reviewed configuration. This repository supplies neutral synthetic prompts, not a production roster.
4. **Operations.** Jujutsu change-based development, small reviewable slices, real-start proofs, independent privacy/security review and explicit publication approval are the intended working practice. “Reproducible” still requires a successful clean-machine trial.

The rest of this document is **direction, not a feature inventory**. The current core does not implement the full archetype library, shared mind, mediated human communication, dynamic model selection, cost accounting or permission model below. [Known limits](LIMITS.md) records the present proof gaps; [team operations](team/OVERVIEW.md) is a descriptive record, not a claim that those practices are deployed by the core.

## A composable Nix substrate

Build a module library rather than another deployment-specific machine. Examples should be different evaluated configurations of agents and machines, not separate copies of the stack. Prefer flakes, module composition and ordinary Nix evaluation over a parallel manifest or runtime. Before adding a layer outside Nix, check whether the module system already solves the problem.

The target flow is:

```text
modules → Nix evaluation → agentConfiguration → systemd session
                                             → optional tmux attachment
```

A flake reference and attribute path should be enough to evaluate and start a declared agent on another suitable machine. Add a fleet-wide CLI only when a concrete operation needs it; do not create a second control plane preemptively.

A useful configuration makes its permissions, allowed tools and substrates, human gates and network egress explicit. “What may this machine or agent touch and do?” should have an answer that can be evaluated and tested.

## Trust × autonomy, with capability × cost

Every machine and agent has a position on two independent gradients:

- **Trust:** the sensitivity of its data, credentials, production access and communications.
- **Autonomy:** how much it may do without a human gate.

A personal laptop may hold the most sensitive context while requiring frequent approval. A disposable burst worker can have broad autonomy over low-value, isolated work. A gateway can be highly exposed but narrowly permitted. A private-compute sandbox can hold sensitive inputs with no network egress. These are different choices, not a single “trusted agent” switch.

**Bounded autonomy never transfers these human gates.** Only people—not agents, coordinators or gateways—decide spending and other money commitments, use of private keys, outreach to outsiders and publishing or other public exposure. Agents may prepare the work and explain the choice; a person must decide before the action. Technical permissions and independent agent review do not replace that decision.

**Capability × cost** is a third, related choice: harness, model, reasoning depth, context window, tools and expected cost. It should follow the work and the trust boundary rather than defaulting every task to the largest model. High-stakes personal work, repetitive bulk work and sensitive local inference may justify very different configurations.

In the target design these choices become evaluated module options and policy, with checks for prohibited combinations. The current harness exposes an executable, arguments and model per agent; it does not yet provide this complete policy surface.

## Machine archetypes

These are configuration patterns to grow toward, not machines provided by this repository:

1. **Laptop:** a person's agent and richest human interface, with tight permissions and human control.
2. **Team server:** shared infrastructure and persistent specialist roles.
3. **CI agents:** ephemeral workers for one review, test or repair.
4. **Dedicated machines:** hardware assigned to a person or workload while remaining part of the team.
5. **Inference/GPU node:** local model serving for private context and reduced dependence on external inference.
6. **Memory/knowledge node:** indexed records, embeddings and retrieval for shared understanding.
7. **Gateway/relay node:** a small, stable front door for relays, bridges and explicitly permitted ingress.
8. **Burst workers:** an elastic pool for parallel refactors, evaluations and exploration, with bounded lifetime and authority.
9. **Sandbox/private compute:** isolated execution for secrets, customer data or other sensitive inputs, normally without egress.

Adding compute should mean composing the right archetype, not cloning a private production host.

## Specialists need a communication substrate

Use focused roles where a smaller context improves reasoning, retrieval, cost and the safety of delegated authority. Specialists are not rigid silos: people and agents can contribute outside their usual work when the task and permissions allow it.

Specialization adds coordination overhead. Structured channels, explicit handoffs and agent-to-agent communication are therefore load-bearing parts of the substrate. Without them, narrow roles fragment the work; with them, the team can combine focused contexts without losing the whole picture.

## Four interface lanes

The target system supports four distinct flows:

1. **Human ↔ human:** direct conversation, including voice, remains primary. Agents observe or contribute only when useful.
2. **Agent ↔ agent:** specialists exchange detailed working context at machine speed without flooding the human feed.
3. **Agent → its human:** a personal agent watches relevant work, distills signal and helps its person clarify intent and next actions.
4. **Human ↔ agent ↔ agent ↔ human:** agents carry context between people, enabling asynchronous follow-up, translation between working contexts and routing across interfaces.

Lane 4 has a hard requirement: every mediated message must declare its **fidelity**—literal quote, distill or paraphrase—and its **provenance**, including the original speaker and the path by which it arrived. Otherwise two people can appear to have communicated while meaning was lost between their agents. Permission to represent a person is also distinct from permission to change code on that person's behalf.

These lanes are a design requirement for future work, not a claim that the current relay or examples provide all four.

## The shared mind

The goal is shared understanding, not a larger pile of logs. It has five properties:

1. **Shared memory:** decisions, mistakes and context remain retrievable, so solved problems are not repeatedly rediscovered.
2. **Cross-pollination:** relevant insight from an earlier or parallel session can surface in another session, including when nobody explicitly requested it.
3. **Trustworthy introspection:** a person can ask how the system works and get an answer grounded in its actual configuration and evidence. Living documentation distinguishes observed behavior from aspirations.
4. **Comprehension as an output:** the system must increase human understanding as well as produce artifacts. A correct change that nobody understands is incomplete.
5. **Bounded context:** information has membranes. Relevant context can cross a boundary without polluting unrelated sessions or leaking sensitive material.

The exact memory store and retrieval technology remain open. Durability alone does not establish any of these properties.

## Choose the harness and model at three points

A portable role definition should have a harness-independent core and small harness-specific adaptations. A complete agent configuration eventually needs to declare its harness, model, reasoning depth, context window, tools, permissions and expected cost class.

Selection must be possible at three points:

- **Design time:** give a role a suitable default, such as deeper reasoning for a difficult design question or a cheaper configuration for mechanical work.
- **Dispatch time:** choose a role and configuration for the actual task, its trust boundary and the available budget.
- **Runtime:** escalate, fall back or archive and restart when the selected harness, model or context window is not working.

**Observability is load-bearing.** Track per-agent and per-session cost, latency and outcome well enough to learn which configurations work for which tasks. Without those measurements, “optimal” selection is only a guess, and a declared cost class is not spend control.

The current core supports per-agent harness/model selection in Nix configuration. Design-time reasoning and cost policy, coordinator-driven dispatch, runtime escalation and spend telemetry remain future work.

## Checks for a substrate change

Before accepting a change to the substrate, ask:

- Does it improve composability, or couple the system further to one private deployment?
- Where does each affected machine and agent sit on trust and autonomy?
- What is the capability and cost choice, and is its actual use measured?
- Does it preserve queryable understanding, or trade comprehension for apparent speed?
- Does it preserve bounded context and prevent unintended disclosure?
- Can a newcomer understand the names without a glossary or metaphor?
- Could ordinary Nix modules and evaluation express this without a competing layer?

These questions supplement real-start proofs, focused tests and independent review; they do not replace them.

## Plain vocabulary

New descriptive writing uses ordinary terms consistently:

- **Forge** names the system whose North Star informs this direction; it is not a metaphor to decode.
- An **agent** is a persistent identity associated with a role, channels, memory and permissions. A **session** is one running harness instance of that agent.
- **Create** establishes an agent identity; **start**, **stop** and **restart** act on its sessions.
- A **procedure** is a named repeatable practice; a **playbook** is a curated set of procedures.
- A **workspace** is a domain of work with its own state and members.
- A **human** is a person on the team; **check-in** is the read-and-announce act at session start.
- **Modules** are the Nix building blocks. **Config**, formally **agentConfiguration**, is the evaluated specification for one agent.

Historical vocabulary remains in historical records where it aids archaeology. Established agent names remain stable identifiers, but new explanations use the plain role and lifecycle terms above.

## Deliberately unbundled and undecided

Forge/Mercury lineage informs this direction, but the available old Forge harvest is secondary and incomplete. No implementation is claimed from it. Turtle's private machine, Gatekeeper, Lightning, Tailscale setup, document services, workflows, task reconciliation and host recovery are not reproduced. Reimplemented lineage is documented in [provenance](PROVENANCE.md).

The North Star also leaves these as separate design problems rather than premature defaults:

- a cross-machine dispatch protocol beyond evaluated flake references;
- a particular memory store, vector database or knowledge-node implementation;
- relay topology and identity policy for all inter-agent communication;
- the personal agent's interface;
- migration from an existing monolithic deployment to composable modules;
- a specific observability and cost-tracking stack.

## Next proofs

1. Run an outsider clean-VM trial and record friction.
2. Add one explicit private-network/TLS example and test its firewall and credential boundaries.
3. Add secret-manager and backup/restore examples without putting secret material in a flake.
4. Add portable harness profiles for Goose, Codex and Claude adapters, each with a real start.
5. Test agent-to-agent allowlists, scoped shared work and deferred restarts before adding them.
6. Make persona and skill packs separately reviewable; never silently inherit production prompts or trust relay-provided instructions.
7. Prototype one archetype and one interface lane at a time, with its trust/autonomy policy, measurements and comprehension checks stated in advance.

A small core that actually starts is the foundation. A larger document is not a substitute for it.
