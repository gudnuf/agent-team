# Synthetic agent-only machine using owner-delegated relay identities.
{ agent-team, ... }: {
  imports = [ agent-team.nixosModules.default ];
  services.agent-team = {
    # relay.enable = false on this machine; TLS/private network is separate.
    model-gateway = {
      enable = true;
      model = "your-model";
      providerBaseUrl = "https://provider.private.example/v1";
    };
    harness = {
      enable = true;
      relayUrl = "wss://buzz.private.example";
      keyDir = "/var/lib/agent-team/secrets";
      ownerPubkeyFile = "/var/lib/agent-team/owner.pub";
      authTagFile = name: "/var/lib/agent-team/secrets/${name}-auth.env";
      agents.assistant.model = "your-model";
    };
    hermes = {
      enable = false; # opt in after its runtime key and owner pubkey are installed
      identity = "coordinator";
      relayUrl = "wss://buzz.private.example";
      keyFile = "/var/lib/agent-team/secrets/coordinator.env";
      ownerPubkeyFile = "/var/lib/agent-team/owner.pub";
      model = "your-model";
    };
  };
  # Install the agent's own key, owner public key and owner-signed auth-tag
  # file root-only. Do not install the external owner's private key. Provider
  # credential is in /var/lib/agent-team/secrets/provider.env.
}
