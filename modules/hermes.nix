# Native Hermes messaging gateway. It shares only a runtime Buzz identity and
# local LiteLLM client credential, never an upstream provider credential.
{
  config,
  lib,
  pkgs,
  agentTeam,
  ...
}:
let
  cfg = config.services.agent-team.hermes;
  stateDir = "/var/lib/agent-team/hermes";
  hermesHome = "${stateDir}/.hermes";
  credentials = pkgs.writeShellScript "agent-team-hermes-credentials" ''
    set -eu
    export PATH=${lib.makeBinPath [ pkgs.coreutils ]}
    umask 0077
    tmp=${hermesHome}/.env.new
    {
      cat ${cfg.keyFile}
      cat ${config.services.agent-team.model-gateway.clientEnvironmentFile}
      printf 'BUZZ_ALLOWED_USERS=%s\n' "$(cat ${cfg.ownerPubkeyFile})"
    } > "$tmp"
    chown ${cfg.user}:${cfg.group} "$tmp"
    chmod 0600 "$tmp"
    mv "$tmp" ${hermesHome}/.env
  '';
in
{
  options.services.agent-team.hermes = {
    enable = lib.mkEnableOption "native Hermes on Buzz";
    user = lib.mkOption {
      type = lib.types.str;
      default = "agent-team-hermes";
    };
    group = lib.mkOption {
      type = lib.types.str;
      default = "agent-team-hermes";
    };
    identity = lib.mkOption {
      type = lib.types.str;
      default = "coordinator";
    };
    relayUrl = lib.mkOption {
      type = lib.types.str;
      default = config.services.agent-team.relay.publicUrl;
    };
    ownerPubkeyFile = lib.mkOption {
      type = lib.types.str;
      default = "${config.services.agent-team.relay.stateDir}/keys/owner.pub";
    };
    keyFile = lib.mkOption {
      type = lib.types.str;
      default = "${config.services.agent-team.relay.stateDir}/keys/${cfg.identity}.env";
    };
    model = lib.mkOption {
      type = lib.types.str;
      default = config.services.agent-team.model-gateway.model;
    };
    modelBaseUrl = lib.mkOption {
      type = lib.types.str;
      default = "http://127.0.0.1:${toString config.services.agent-team.model-gateway.port}/v1";
    };
    contextLength = lib.mkOption {
      type = lib.types.ints.positive;
      default = 65536;
      description = "Context window actually configured on the model runtime; Hermes requires at least 64,000 tokens.";
    };
    systemPrompt = lib.mkOption {
      type = lib.types.lines;
      default = "You are the coordinator of a small synthetic team. Keep replies concise and useful.";
    };
  };
  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion =
          !config.services.agent-team.relay.enable
          || lib.elem cfg.identity config.services.agent-team.relay.identities;
        message = "With a local relay, the Hermes identity must appear in relay.identities; remote hosts provision their own key file.";
      }
      {
        assertion = cfg.contextLength >= 64000;
        message = "Hermes requires a context window of at least 64,000 tokens.";
      }
    ];
    users.groups.${cfg.group} = { };
    users.users.${cfg.user} = {
      isSystemUser = true;
      group = cfg.group;
      home = stateDir;
      description = "Synthetic Hermes coordinator";
    };
    services.hermes-agent = {
      enable = true;
      inherit stateDir;
      user = cfg.user;
      group = cfg.group;
      createUser = false;
      workingDirectory = "${stateDir}/workspace";
      restart = "always";
      restartSec = 10;
      environmentFiles = [ ];
      extraPackages = [ agentTeam.buzzPackage ];
      settings = {
        model = {
          default = cfg.model;
          provider = "custom";
          base_url = cfg.modelBaseUrl;
          api_key = "\${OPENAI_COMPAT_API_KEY}";
          api_mode = "chat_completions";
          context_length = cfg.contextLength;
        };
        group_sessions_per_user = false;
        display = {
          busy_input_mode = "steer";
          tool_progress = "off";
          platforms.buzz.tool_progress = "off";
        };
        memory = {
          memory_enabled = false;
          user_profile_enabled = false;
        };
        kanban = {
          dispatch_in_gateway = false;
          notify_in_gateway = false;
        };
        auxiliary.background_review.enabled = false;
        curator.enabled = false;
        approvals.approvers = [ ];
        skills = {
          external_dirs = [ ];
          auto_load = [ ];
          project_discovery = false;
        };
        gateway.platforms.buzz = {
          enabled = true;
          extra = {
            relay_url = cfg.relayUrl;
            cli_path = "${agentTeam.buzzPackage}/bin/buzz";
            channels = [ ];
            require_mention = true;
            allow_all_users = false;
            # BUZZ_ALLOWED_USERS is composed from ownerPubkeyFile at start.
            allowed_users = [ ];
            busy_input_mode = "steer";
          };
        };
      };
      hermesHomeFiles = {
        "SOUL.md" = cfg.systemPrompt;
        ".no-bundled-skills" = "No optional bundled skills in the minimal core.\n";
      };
    };
    systemd.tmpfiles.rules = [
      "d ${stateDir} 0700 ${cfg.user} ${cfg.group} - -"
      "d ${hermesHome} 0700 ${cfg.user} ${cfg.group} - -"
      "d ${stateDir}/workspace 0700 ${cfg.user} ${cfg.group} - -"
    ];
    systemd.services.hermes-agent = {
      after =
        lib.optionals config.services.agent-team.relay.enable [ "agent-team-identities.service" ]
        ++ lib.optionals config.services.agent-team.model-gateway.enable [
          "agent-team-gateway-env.service"
        ]
        ++ [ "network-online.target" ];
      requires =
        lib.optionals config.services.agent-team.relay.enable [ "agent-team-identities.service" ]
        ++ lib.optionals config.services.agent-team.model-gateway.enable [
          "agent-team-gateway-env.service"
        ];
      wants = [ "network-online.target" ];
      serviceConfig = {
        ExecStartPre = [ "+${credentials}" ];
        UMask = lib.mkForce "0077";
        ProtectHome = lib.mkForce true;
        ReadWritePaths = [ stateDir ];
        MemoryMax = "4G";
        TasksMax = 512;
      };
    };
  };
}
