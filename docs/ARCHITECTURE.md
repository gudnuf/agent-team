# Architecture

```text
                    private TLS/network boundary (your site)
                                   |
                         Buzz relay + Postgres
                           Redis + Silo objects
                                   |
                     authenticated WebSocket/HTTP
                         /                   \
              Buzz ACP bridge             Hermes gateway
                    |                            |
             ACP-compatible harness       native Hermes runtime
             (buzz-agent by default)             |
                    |                            |
                 MCP tools                    Hermes tools
                    \                            /
                     \    loopback LiteLLM     /
                              |
                    provider credentials at runtime
                              |
                 your OpenAI-compatible provider
```

## Trust boundaries

- **Relay:** membership required; loopback host publication by default. It owns its own generated signing key and database/cache/object-store credentials.
- **Harness:** separate Unix user and private home per agent. Owner-only inbound gate, thread-scoped sessions, no implicit agent-to-agent trust. A root preparer mints or installs the agent-bound NIP-OA `BUZZ_AUTH_TAG`, bootstraps the relay's owner mapping, then passes the attestation to ACP. The owner private key stays outside the agent environment. The default native harness has tools and can execute code; sandboxing is containment, not a permission model for arbitrary tasks.
- **Hermes:** a separate identity and state directory. Only the configured owner pubkey can drive it through Buzz. Its native upstream module is used rather than a hand-written imitation.
- **Model gateway:** binds to loopback. Agents receive a generated local credential, not the upstream provider credential. The local credential does not make a loopback service safe to expose publicly.
- **Test model:** a deterministic fixture, not a model and not a mock of any agent/relay/gateway protocol. It proves wiring, not inference quality.

## State

`/var/lib/agent-team/relay` contains relay data and runtime identities; `/var/lib/agent-team/agents/<name>` contains harness state; `/var/lib/agent-team/hermes` contains Hermes state. `/var/lib/agent-team/secrets` holds model credentials. Runtime env files are root-owned and are not copied into the Nix store. Back up state and credentials consistently; no backup implementation is included.

## Multi-machine

Run only the relay module on the relay host. Run the gateway and selected agent modules on an agent host. Generate agent keys on the agent host and install the owner public key there. For ACP agents, share the public key with the owner, provision an agent-bound NIP-OA attestation on the agent host, and do not directly admit that identity to relay membership; direct admission bypasses the owner mapping used by ACP metrics. For directly admitted identities such as the current Hermes example, copy only the public key to the relay host and admit it with `agent-team-admin`. Point each agent at the relay's private WebSocket URL and add it to its intended private channels. Use independent state directories and credentials. The examples deliberately do not invent DNS, Tailscale or firewall automation.

## Start order

The relay's owner key is made before a generated-owner relay starts. The storage/relay network starts next, then agent identities/membership, model gateway, harnesses and Hermes. The first-start owner/member commands are idempotent about existing key files. A deleted state directory is a new team, not a recoverable migration.
