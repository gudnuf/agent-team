# Synthetic relay-only machine. Import into a complete NixOS host configuration.
{ agent-team, ... }: {
  imports = [ agent-team.nixosModules.default ];
  services.agent-team.relay = {
    enable = true;
    host = "buzz.private.example";
    publicUrl = "wss://buzz.private.example";
    publicBaseUrl = "https://buzz.private.example";
    ownerPubkey = "REPLACE_WITH_YOUR_64_HEX_PUBLIC_KEY";
    # Do not `add-member` remote NIP-OA agents. Direct membership takes
    # precedence over delegation in Buzz 0.3.0 and leaves agent_owner_pubkey
    # unset. Share only the agent public key so the owner can mint its
    # agent-bound auth tag and add it to the intended private channels.
    # Relay-local delegated identities use `delegatedIdentities` instead.
  };
  # Provision TLS/private-network access and firewall policy separately.
}
