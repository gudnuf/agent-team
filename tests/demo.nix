{
  pkgs,
  agentTeamFlake,
  buzzPackage,
  litellm,
}:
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

    def messages(channel, kinds="9"):
        raw = public(
            "set -a; . /var/lib/agent-team/relay/keys/owner.env; set +a; "
            "export BUZZ_RELAY_URL=ws://localhost:3000; "
            f"buzz --format json messages get --channel {channel} --kinds {kinds} --limit 100"
        )
        return json.loads(raw)

    def assert_metric(agent, owner, _last_try=False):
        # Kind 44200 is channel-less. Query its persisted, owner-authorized
        # record directly instead of using messages get (whose #h filter cannot
        # match a metric). This never reads the private runtime environment.
        count = public(
            "docker exec agent-team-postgres psql -U buzz -d buzz -Atc "
            "\"SELECT count(*) FROM events WHERE kind = 44200 "
            f"AND pubkey = decode('{agent}', 'hex') "
            "AND tags @> jsonb_build_array(jsonb_build_array('p', "
            f"'{owner}'))\""
        )
        if int(count) == 0:
            assert not _last_try, "no stored kind-44200 metric with the synthetic owner p tag"
            return False
        print(f"METRIC_ACCEPTED kind=44200 count={count} owner_link=expected")
        return True

    def owner_link(agent, owner):
        return public(
            "docker exec agent-team-postgres psql -U buzz -d buzz -Atc "
            "\"SELECT encode(agent_owner_pubkey, 'hex') FROM users "
            f"WHERE pubkey = decode('{agent}', 'hex') AND agent_owner_pubkey IS NOT NULL\""
        ) == owner

    def wait_reply(channel, author, marker):
        def check(_last_try=False):
            found = any(marker in (message.get("content") or "")
                        for message in messages(channel)
                        if message.get("pubkey") == author)
            if found:
                print(f"REPLY_ACCEPTED marker={marker} author={author}")
            else:
                # Preserve every relevant journal even when one unit is absent
                # or fails. Diagnostics must not hide the original timeout.
                for unit, destination in [
                    ("agent-team-harness-assistant", "harness"),
                    ("hermes-agent", "hermes"),
                    ("litellm", "litellm"),
                ]:
                    machine.execute(
                        f"journalctl -u {unit}.service --no-pager > /tmp/{destination}.log"
                    )
                    machine.copy_from_machine(
                        f"/tmp/{destination}.log", f"{marker}-{destination}.log"
                    )
            return found
        with machine.nested(f"waiting for {marker}"):
            retry(check, timeout_seconds=240)

    machine.start()
    machine.wait_for_unit("multi-user.target", timeout=300)
    machine.wait_for_unit("synthetic-model.service")
    machine.wait_for_unit("agent-team-owner-key.service")
    machine.wait_for_unit("docker-agent-team-relay.service", timeout=240)
    machine.wait_for_unit("agent-team-identities.service", timeout=240)
    machine.wait_for_unit("litellm.service", timeout=240)
    machine.wait_until_succeeds("curl -fsS http://127.0.0.1:3001/_readiness", timeout=120)
    machine.wait_until_succeeds("curl -fsS http://127.0.0.1:4400/health/liveliness", timeout=120)

    # Admit channel members before starting the messaging agents. A private
    # channel membership is separate from relay membership: the assistant is
    # deliberately not directly admitted to the relay, so its NIP-OA owner link
    # must be used. Hermes parks a transport when discovery finds no channels.
    owner = public("cat /var/lib/agent-team/relay/keys/owner.pub")
    assistant = private("cat /var/lib/agent-team/relay/keys/assistant.pub")
    coordinator = private("cat /var/lib/agent-team/relay/keys/coordinator.pub")
    direct_members = public(
        "docker exec agent-team-postgres psql -U buzz -d buzz -Atc "
        f"\"SELECT pubkey FROM relay_members WHERE pubkey = '{assistant}'\""
    )
    assert direct_members == "", "assistant must use ViaOwner, not direct relay membership"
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
    retry(lambda _last_try: owner_link(assistant, owner), timeout_seconds=30)
    # ACP emits this INFO line only after its asynchronous subscription setup;
    # wait for the pinned owner's verification message rather than racing it.
    machine.wait_until_succeeds(
        "journalctl -u agent-team-harness-assistant.service --no-pager "
        "| grep -q 'owner resolved from BUZZ_AUTH_TAG'",
        timeout=30,
    )
    print("OWNER_LINK_ACCEPTED: NIP-OA ViaOwner bootstrap materialized the synthetic owner")
    machine.wait_until_succeeds("journalctl -u hermes-agent.service --no-pager | grep -q 'Hermes Gateway Starting'", timeout=180)

    channel = public("jq -r '.channel_id // .id' /tmp/channel-assistant.json")
    machine.wait_until_succeeds(
        f"journalctl -u agent-team-harness-assistant.service --no-pager "
        f"| grep -q 'subscribed to channel {channel}'",
        timeout=30,
    )
    public(
        "set -a; . /var/lib/agent-team/relay/keys/owner.env; set +a; "
        "export BUZZ_RELAY_URL=ws://localhost:3000; "
        f"buzz messages send --channel {channel} --mention {assistant} --content - <<'EOF'\n"
        "@Assistant use your shell tool to write demo-output.txt in your work directory; then reply with HARNESS_OK.\nEOF"
    )
    retry(lambda _last_try: assert_metric(assistant, owner), timeout_seconds=30)
    wait_reply(channel, assistant, "HARNESS_OK")
    machine.succeed("grep -q 'synthetic harness write' /var/lib/agent-team/agents/assistant/work/demo-output.txt")

    channel = public("jq -r '.channel_id // .id' /tmp/channel-coordinator.json")
    # This Hermes pin emits WARNING+ through the journal while its adapter's
    # INFO logger is suppressed. A mention can arrive before this asynchronous
    # subscription is live and be missed, so wait for the relay's REQ before
    # sending the prompt. The real reply below remains the transport assertion.
    machine.wait_until_succeeds("journalctl -u docker-agent-team-relay.service --no-pager | grep -q 'hermes-buzz-membership'", timeout=180)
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
    machine.succeed("! grep -E 'POST /events returned non-retriable HTTP 403|agent-turn-metric.*registered owner' /tmp/harness.log")
    machine.succeed("stat -c '%a' /run/agent-team-harness/assistant/agent.env | grep -qx 600")
    machine.copy_from_machine("/tmp/harness.log", "harness.log")
    print("PASS: HARNESS_OK and HERMES_OK; real relay stored an authorized kind-44200 metric and both synthetic replies")
    machine.shutdown()
  '';
}
