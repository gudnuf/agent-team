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
    _module.args.agentTeam = { inherit buzzPackage; litellmPackage = litellm; };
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
        def check():
            return any(marker in (message.get("content") or "")
                       for message in messages(channel)
                       if message.get("pubkey") == author)
        with machine.nested(f"waiting for {marker}"):
            retry(check, timeout=240)

    machine.start()
    machine.wait_for_unit("multi-user.target", timeout=300)
    machine.wait_for_unit("synthetic-model.service")
    machine.wait_for_unit("agent-team-owner-key.service")
    machine.wait_for_unit("docker-agent-team-relay.service", timeout=240)
    machine.wait_for_unit("agent-team-identities.service", timeout=240)
    machine.wait_for_unit("litellm.service", timeout=240)
    machine.wait_until_succeeds("curl -fsS http://127.0.0.1:3001/_readiness", timeout=120)
    machine.wait_until_succeeds("curl -fsS http://127.0.0.1:4400/health/liveliness", timeout=120)
    machine.wait_for_unit("agent-team-harness-assistant.service", timeout=120)
    machine.wait_for_unit("hermes-agent.service", timeout=240)
    machine.wait_until_succeeds("journalctl -u hermes-agent.service --no-pager | grep -q 'Hermes Gateway Starting'", timeout=180)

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
