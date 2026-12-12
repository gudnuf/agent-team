# Site values for the disposable local example. Public identities are not used.
{ ... }: {
  networking.hostName = "agent-team-local";
  services.agent-team = {
    relay = {
      enable = true;
      identities = [ "coordinator" ];
      delegatedIdentities = [ "assistant" ];
    };
    model-gateway = {
      enable = true;
      model = "synthetic-small";
      providerBaseUrl = "http://127.0.0.1:4401/v1";
    };
    harness = {
      enable = true;
      # Generated local control identity only; never an external owner's key.
      ownerPrivateKeyFile = "/var/lib/agent-team/relay/keys/owner.env";
      agents.assistant.systemPrompt = ''
        You are Assistant, a synthetic Buzz team member.
        The owner will ask you to write demo-output.txt in your work directory.
        Do that with your shell tool, then send a Buzz reply containing exactly HARNESS_OK.
      '';
    };
    hermes = {
      enable = true;
      systemPrompt = "You are Coordinator, a synthetic Hermes team member. Reply with HERMES_OK when asked.";
    };
  };
}
