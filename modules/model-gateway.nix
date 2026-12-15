# One loopback LiteLLM door. Provider credentials stay in root-owned env files.
{
  config,
  lib,
  pkgs,
  agentTeam,
  ...
}:
let
  cfg = config.services.agent-team.model-gateway;
in
{
  options.services.agent-team.model-gateway = {
    enable = lib.mkEnableOption "the local LiteLLM gateway";
    port = lib.mkOption {
      type = lib.types.port;
      default = 4400;
    };
    package = lib.mkOption {
      type = lib.types.package;
      default = agentTeam.litellmPackage;
    };
    providerEnvironmentFile = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/agent-team/secrets/provider.env";
      description = "Root-only file containing PROVIDER_API_KEY; never a Nix store path.";
    };
    providerBaseUrl = lib.mkOption {
      type = lib.types.str;
      example = "https://openai-compatible.provider.example/v1";
      description = "Provider base URL. The local test uses a loopback stub.";
    };
    model = lib.mkOption {
      type = lib.types.str;
      example = "your-model-name";
    };
    clientEnvironmentFile = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/agent-team/secrets/gateway-client.env";
      readOnly = true;
    };
  };
  config = lib.mkIf cfg.enable {
    services.litellm = {
      enable = true;
      package = cfg.package;
      host = "127.0.0.1";
      port = cfg.port;
      environmentFile = "/run/agent-team-model-gateway/env";
      settings = {
        model_list = [
          {
            model_name = cfg.model;
            litellm_params = {
              model = "openai/${cfg.model}";
              api_base = cfg.providerBaseUrl;
              api_key = "os.environ/PROVIDER_API_KEY";
              max_parallel_requests = 2;
            };
          }
        ];
        router_settings = {
          routing_strategy = "simple-shuffle";
          timeout = 120;
          num_retries = 2;
          retry_after = 1;
          allowed_fails = 3;
          cooldown_time = 10;
        };
        general_settings.master_key = "os.environ/LITELLM_MASTER_KEY";
        litellm_settings.telemetry = false;
      };
    };
    systemd.tmpfiles.rules = [ "d /var/lib/agent-team/secrets 0700 root root -" ];
    systemd.services.litellm.serviceConfig = {
      Restart = "always";
      RestartSec = "5s";
    };
    systemd.services.agent-team-gateway-env = {
      description = "Compose runtime model-gateway credentials";
      wantedBy = [ "multi-user.target" ];
      before = [ "litellm.service" ];
      requiredBy = [ "litellm.service" ];
      path = [
        pkgs.coreutils
        pkgs.openssl
        pkgs.gnugrep
      ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        UMask = "0077";
        RuntimeDirectory = "agent-team-model-gateway";
        RuntimeDirectoryPreserve = true;
      };
      script = ''
        grep -q '^PROVIDER_API_KEY=.' ${cfg.providerEnvironmentFile} || {
          echo "install PROVIDER_API_KEY in ${cfg.providerEnvironmentFile}" >&2; exit 1;
        }
        if [ ! -s ${cfg.clientEnvironmentFile} ]; then
          printf 'OPENAI_COMPAT_API_KEY=sk-local-%s\n' "$(openssl rand -hex 24)" > ${cfg.clientEnvironmentFile}
        fi
        {
          cat ${cfg.providerEnvironmentFile}
          sed -n 's/^OPENAI_COMPAT_API_KEY=/LITELLM_MASTER_KEY=/p' ${cfg.clientEnvironmentFile}
        } > /run/agent-team-model-gateway/env
      '';
    };
  };
}
