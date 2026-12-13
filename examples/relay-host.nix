# Synthetic relay-only machine. Import into a complete NixOS host configuration.
{ agent-team, ... }: {
  imports = [ agent-team.nixosModules.default ];
  services.agent-team.relay = {
    enable = true;
    host = "buzz.private.example";
    publicUrl = "wss://buzz.private.example";
    publicBaseUrl = "https://buzz.private.example";
    ownerPubkey = "REPLACE_WITH_YOUR_64_HEX_PUBLIC_KEY";
    # The agent host owns its own identities and private keys. Add their public
    # keys with agent-team-admin after generating them there; do not copy keys.
  };
  # Provision TLS/private-network access and firewall policy separately.
}
