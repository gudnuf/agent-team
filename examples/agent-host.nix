# Synthetic agent-only machine. Its identities are admitted on the relay host.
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
  # Install keyDir/<agent>.env, Hermes keyFile and ownerPubkeyFile root-only,
  # then admit each public key on the relay. Provider credential is in
  # /var/lib/agent-team/secrets/provider.env. No private key is in this file.
}
