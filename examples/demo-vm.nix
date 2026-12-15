# Only the disposable VM. Not part of a real host configuration.
{
  config,
  lib,
  pkgs,
  agentTeam,
  ...
}:
let
  images = pkgs.callPackage ../tests/images.nix { };
  archives = {
    agent-team-relay = images.buzz;
    agent-team-postgres = images.postgres;
    agent-team-redis = images.redis;
    agent-team-silo = images.silo;
  };
  tag =
    name:
    if name == "agent-team-relay" then
      "ghcr.io/block/buzz:0.3.0"
    else if name == "agent-team-postgres" then
      "postgres:17-alpine"
    else if name == "agent-team-redis" then
      "redis:7-alpine"
    else
      "pgsty/silo:RELEASE.2026-09-16T00-00-00Z";
in
{
  fileSystems."/" = {
    device = "none";
    fsType = "tmpfs";
    options = [
      "defaults"
      "size=2G"
      "mode=755"
    ];
  };
  boot.loader.grub.enable = false;
  system.stateVersion = "26.05";
  documentation.enable = false;
  virtualisation = {
    memorySize = 6144;
    cores = 4;
    diskSize = 16384;
    docker.enable = true;
    docker.daemon.settings.features.containerd-snapshotter = false;
  };
  virtualisation.oci-containers.backend = lib.mkForce "docker";
  services.agent-team.relay = {
    allowTagOnlyImages = true;
    relayImage = tag "agent-team-relay";
    postgresImage = tag "agent-team-postgres";
    redisImage = tag "agent-team-redis";
    siloImage = tag "agent-team-silo";
    mcImage = "pgsty/mc:RELEASE.2026-09-16T00-00-00Z";
  };
  systemd.services.agent-team-load-images = {
    description = "Load pinned disposable relay images";
    wantedBy = [ "multi-user.target" ];
    before = [
      "docker-agent-team-postgres.service"
      "docker-agent-team-redis.service"
      "docker-agent-team-silo.service"
      "docker-agent-team-relay.service"
      "agent-team-bucket.service"
    ];
    requiredBy = [
      "docker-agent-team-relay.service"
      "agent-team-bucket.service"
    ];
    after = [ "docker.service" ];
    requires = [ "docker.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    path = [
      pkgs.docker
      pkgs.gnutar
      pkgs.gzip
    ];
    script = ''
      ${lib.concatStrings (
        lib.mapAttrsToList (name: image: ''
          if ! docker image inspect ${tag name} >/dev/null 2>&1; then
            docker load --input ${image}
          fi
        '') archives
      )}
      if ! docker image inspect ${config.services.agent-team.relay.mcImage} >/dev/null 2>&1; then
        docker load --input ${images.mc}
      fi
    '';
  };
  # Provision channels before starting messaging agents; Hermes deliberately
  # parks a transport when its initial channel discovery finds no channels.
  systemd.services.agent-team-harness-assistant.wantedBy = lib.mkForce [ ];
  systemd.services.hermes-agent.wantedBy = lib.mkForce [ ];
  # A deterministic model, not a mock of Buzz, ACP, Hermes or LiteLLM. It has
  # enough OpenAI tool-call behavior to prove both harness paths end to end.
  systemd.services.synthetic-model = {
    description = "Disposable OpenAI-compatible model fixture";
    wantedBy = [ "multi-user.target" ];
    before = [
      "litellm.service"
      "agent-team-gateway-env.service"
    ];
    requiredBy = [ "litellm.service" ];
    path = [ pkgs.python3 ];
    environment.PYTHONDONTWRITEBYTECODE = "1";
    serviceConfig = {
      DynamicUser = true;
      ExecStart = "${pkgs.python3}/bin/python3 ${../tests/model_fixture.py}";
      Restart = "always";
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      RestrictAddressFamilies = [
        "AF_UNIX"
        "AF_INET"
      ];
    };
  };
  systemd.services.agent-team-test-secrets = {
    description = "Disposable model provider credential";
    wantedBy = [ "multi-user.target" ];
    before = [ "agent-team-gateway-env.service" ];
    requiredBy = [ "agent-team-gateway-env.service" ];
    after = [ "systemd-tmpfiles-setup.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      UMask = "0077";
    };
    script = ''
      install -d -m 0700 /var/lib/agent-team/secrets
      printf 'PROVIDER_API_KEY=local-test-not-a-provider-secret\n' > /var/lib/agent-team/secrets/provider.env
    '';
  };
  environment.systemPackages = with pkgs; [
    agentTeam.buzzPackage
    curl
    jq
    python3
  ];
}
