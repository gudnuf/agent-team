{ pkgs, agentTeamFlake, buzzPackage, litellm }:
pkgs.testers.nixosTest {
  name = "agent-team-local-core";
  skipLint = true;
  nodes.machine = { ... }: {
    imports = [
      agentTeamFlake.nixosModules.default
      ../examples/local.nix
      ../examples/demo-vm.nix
    ];
  };
  testScript = { nodes, ... }: ''
    import json

    def public(command):
        return machine.succeed(command).strip()

    def private(command):
        return machine.succeed(command).strip()

    def messages(channel):
        raw = public(
            "set -a; . /var/lib/agent-team/relay/keys/owner.env; set +a; "
            "export BUZZ_RELAY_URL=ws://localhost:3000; "
            f"buzz --format compact messages get --channel {channel} --limit 100"
        )
        return json.loads(raw)

    def wait_reply(channel, author, marker):
        def check(_last_try=False):
            return any(marker in (message.get("content") or "")
                       for message in messages(channel)
                       if message.get("pubkey") == author)
        with machine.nested(f"waiting for {marker}"):
            retry(check, timeout_seconds=240)
            # Preserve the synthetic conversation on failure, without ever
            # printing private keys or full service environment.
            machine.succeed("journalctl -u agent-team-harness-assistant.service --no-pager > /tmp/harness.log")
            machine.copy_from_machine("/tmp/harness.log", f"{marker}-harness.log")

    machine.start()
    machine.wait_for_unit("multi-user.target", timeout=300)
    machine.wait_for_unit("synthetic-model.service")
    machine.wait_for_unit("agent-team-owner-key.service")
    machine.wait_for_unit("docker-agent-team-relay.service", timeout=240)
    machine.wait_for_unit("agent-team-identities.service", timeout=240)
    machine.wait_for_unit("litellm.service", timeout=240)
    machine.wait_until_succeeds("curl -fsS http://127.0.0.1:3001/_readiness", timeout=120)
    machine.wait_until_succeeds("curl -fsS http://127.0.0.1:4400/health/liveliness", timeout=120)

    # Admit synthetic members before starting the messaging agents. An admitted
    # member must not send a redundant join request to a private channel.
    # Hermes parks a transport when initial channel discovery finds none.
    assistant = private("cat /var/lib/agent-team/relay/keys/assistant.pub")
    coordinator = private("cat /var/lib/agent-team/relay/keys/coordinator.pub")
    for name in ["Assistant", "Coordinator"]:
        public(
            "set -a; . /var/lib/agent-team/relay/keys/owner.env; set +a; "
            "export BUZZ_RELAY_URL=ws://localhost:3000; "
            f"buzz channels create --name demo-{name.lower()} --type stream --visibility private "
            "--unlisted --description 'Disposable local synthetic acceptance' >/tmp/channel.json; "
            "install -m 0644 /tmp/channel.json /tmp/channel-" + name.lower() + ".json"
        )
        pubkey = assistant if name == "Assistant" else coordinator
        public(
            "set -a; . /var/lib/agent-team/relay/keys/owner.env; set +a; "
            "export BUZZ_RELAY_URL=ws://localhost:3000; "
            f"buzz channels add-member --channel $(jq -r '.channel_id // .id' /tmp/channel-{name.lower()}.json) --pubkey {pubkey} --role member"
        )
    machine.succeed("systemctl start agent-team-harness-assistant.service hermes-agent.service")
    machine.wait_for_unit("agent-team-harness-assistant.service", timeout=120)
    machine.wait_for_unit("hermes-agent.service", timeout=240)
    machine.wait_until_succeeds("journalctl -u hermes-agent.service --no-pager | grep -q 'Hermes Gateway Starting'", timeout=180)

    channel = public("jq -r '.channel_id // .id' /tmp/channel-assistant.json")
    public(
        "set -a; . /var/lib/agent-team/relay/keys/owner.env; set +a; "
        "export BUZZ_RELAY_URL=ws://localhost:3000; "
        f"buzz messages send --channel {channel} --mention {assistant} --content - <<'EOF'\n"
        "@Assistant use your shell tool to write demo-output.txt in your work directory; then reply with HARNESS_OK.\nEOF"
    )
    wait_reply(channel, assistant, "HARNESS_OK")
    machine.succeed("grep -q 'synthetic harness write' /var/lib/agent-team/agents/assistant/work/demo-output.txt")

    channel = public("jq -r '.channel_id // .id' /tmp/channel-coordinator.json")
    public(
        "set -a; . /var/lib/agent-team/relay/keys/owner.env; set +a; "
        "export BUZZ_RELAY_URL=ws://localhost:3000; "
        f"buzz messages send --channel {channel} --mention {coordinator} --content - <<'EOF'\n"
        "@Coordinator reply with exactly HERMES_OK.\nEOF"
    )
    # This Hermes pin emits WARNING+ through the journal while its adapter's
    # INFO logger is suppressed. Relay WS auth plus the real reply below are
    # the transport assertions, not a mere liveness endpoint.
    machine.wait_until_succeeds("journalctl -u docker-agent-team-relay.service --no-pager | grep -q 'hermes-buzz-membership'", timeout=180)
    wait_reply(channel, coordinator, "HERMES_OK")
    machine.succeed("stat -c '%a' /var/lib/agent-team/relay/keys/owner.env | grep -qx 600")
    machine.succeed("stat -c '%a' /var/lib/agent-team/secrets/gateway-client.env | grep -qx 600")
    machine.succeed("journalctl -u litellm.service --no-pager > /tmp/litellm.log")
    machine.copy_from_machine("/tmp/litellm.log", "litellm.log")
    machine.succeed("journalctl -u hermes-agent.service --no-pager > /tmp/hermes.log")
    machine.copy_from_machine("/tmp/hermes.log", "hermes.log")
    machine.succeed("journalctl -u agent-team-harness-assistant.service --no-pager > /tmp/harness.log")
    machine.copy_from_machine("/tmp/harness.log", "harness.log")
    print("PASS: real Buzz + LiteLLM + native Buzz harness + Hermes; synthetic channel replies and tool call")
    machine.shutdown()
  '';
}
